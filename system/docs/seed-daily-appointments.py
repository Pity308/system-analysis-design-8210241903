#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""按天批量生成演示预约：从今天起到下个月同一天，每天随机 1~5 位患者。

走的是系统自己的 HTTP 接口（前台账号 linxiaoyu 登录），不直接写库：
    每位先建档（UC-01）→ 查该日可约时段（UC-02 第 3~4 步）→ 下单。

用法：
    python3 seed-daily-appointments.py                     # 连 127.0.0.1:8080
    python3 seed-daily-appointments.py --base http://47.111.70.208:8080
    python3 seed-daily-appointments.py --min 1 --max 5 --dry-run

注意：
  * 不幂等，跑两次就多一批；想重来请先清掉备注为「演示预约数据」的记录；
  * 某天没有可约时段会自动跳过并记一行，不影响其它日期；
  * 所有患者备注统一写「演示预约数据」，方便事后清理。
"""

import argparse
import json
import random
import sys
import urllib.error
import urllib.request
from datetime import date, timedelta

USER, PWD = "linxiaoyu", "123456"
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) adc-seed/1.0"

SURNAMES = list("王李张刘陈杨黄赵吴周徐孙马朱胡林郭何高罗郑梁谢宋唐许韩冯邓曹彭曾肖田董袁潘蒋蔡余杜叶程苏魏吕丁任沈姚卢姜崔钟谭陆汪范金石廖贾夏韦方白邹孟熊秦邱江尹薛段雷侯龙史陶黎贺顾毛郝龚邵万钱严武戴莫孔向汤")
GIVEN_M = ["建国", "志强", "伟", "磊", "军", "洋", "勇", "杰", "涛", "明", "超", "鹏", "浩", "宇", "晨", "昊", "子轩", "俊杰", "文博", "嘉豪", "一鸣", "思远", "天成", "立诚"]
GIVEN_F = ["秀兰", "敏", "静", "丽", "娟", "芳", "燕", "娜", "婷", "雪", "琳", "静怡", "雨欣", "佳怡", "梦瑶", "思涵", "诗雨", "雅静", "欣怡", "梓涵", "若彤", "可欣", "语桐", "书瑶"]


def call(base, method, path, body=None, token=None, timeout=30):
    data = None if body is None else json.dumps(body, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(base + path, data=data, method=method)
    req.add_header("Content-Type", "application/json; charset=utf-8")
    req.add_header("Accept", "application/json")
    req.add_header("User-Agent", UA)
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read().decode("utf-8")
            return r.status, (json.loads(raw) if raw.strip() else None)
    except urllib.error.HTTPError as e:
        try:
            raw = e.read().decode("utf-8")
        except Exception:
            raw = ""
        return e.code, raw[:300]
    except Exception as e:  # 网络层
        return 0, str(e)


def last_day(year, month):
    if month == 12:
        return date(year, 12, 31)
    return date(year, month + 1, 1) - timedelta(days=1)


def add_months(d, n):
    """与 Java LocalDate.plusMonths 同规则：月末自动收敛（1/31 +1 月 = 2/28）。"""
    y = d.year + (d.month - 1 + n) // 12
    m = (d.month - 1 + n) % 12 + 1
    return date(y, m, min(d.day, last_day(y, m).day))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="http://127.0.0.1:8080")
    ap.add_argument("--min", type=int, default=1)
    ap.add_argument("--max", type=int, default=5)
    ap.add_argument("--dry-run", action="store_true", help="只打印计划，不写数据")
    ap.add_argument("--seed", type=int, default=None, help="固定随机种子，便于复现")
    ap.add_argument("--patient-ids", default=None,
                    help="复用已有档案下单，不再新建患者。格式 15-97 或 15,16,18")
    args = ap.parse_args()
    base = args.base.rstrip("/")
    if args.seed is not None:
        random.seed(args.seed)

    st, login = call(base, "POST", "/api/auth/login", {"username": USER, "password": PWD})
    if st not in (200, 201) or not isinstance(login, dict) or "token" not in login:
        sys.exit(f"登录失败 {st}: {login}\n"
                 "如果返回 403 且内容像网页，说明被 WAF 拦了——把 --base 换成服务器上的 http://127.0.0.1:8080")
    token = login["token"]
    print(f"登录成功：{USER}\n")

    _, clinics = call(base, "GET", "/api/clinics", token=token)
    open_clinics = [c for c in (clinics or []) if c.get("status") == "营业"]
    if not open_clinics:
        sys.exit("没有营业中的诊所，先检查数据")
    _, items = call(base, "GET", "/api/treatment-items", token=token)
    active_items = [i["itemId"] for i in (items or []) if i.get("active")]
    if not active_items:
        active_items = []

    today = date.today()
    end = add_months(today, 1)
    days = []
    d = today
    while d <= end:
        days.append(d)
        d += timedelta(days=1)
    print(f"日期范围：{today} ~ {end}，共 {len(days)} 天；每天 {args.min}~{args.max} 人\n")

    used_phones = set()
    used_names = set()
    created_total = 0
    patient_total = 0
    skipped = []
    per_day = []

    # 复用模式：直接拿已有 patientId 下单，不用再建档
    id_pool = []
    if args.patient_ids:
        for part in args.patient_ids.split(","):
            part = part.strip()
            if "-" in part:
                a, b = part.split("-")
                id_pool.extend(range(int(a), int(b) + 1))
            elif part:
                id_pool.append(int(part))
        random.shuffle(id_pool)
        print(f"复用模式：{len(id_pool)} 个已有档案（{'%d~%d' % (min(id_pool), max(id_pool))}），不再新建患者\n")

    def new_person():
        if id_pool:
            return {"patientId": id_pool.pop(), "fullName": "", "existing": True}
        for _ in range(200):
            gender = random.choice(["男", "女"])
            name = random.choice(SURNAMES) + random.choice(GIVEN_M if gender == "男" else GIVEN_F)
            phone = "139" + "".join(random.choice("0123456789") for _ in range(8))
            if name in used_names or phone in used_phones:
                continue
            used_names.add(name)
            used_phones.add(phone)
            born = date(1955, 1, 1) + timedelta(days=random.randint(0, 365 * 55))
            return {"fullName": name, "phone": phone, "gender": gender,
                    "birthDate": born.isoformat()}
        return None

    def pick_clinic():
        if random.random() < 0.45:
            for c in open_clinics:
                if c.get("clinicId") == 1:
                    return c
        return random.choice(open_clinics)

    def fetch_slots(day, clinic_id, item_ids, minutes):
        q = f"/api/availability?date={day.isoformat()}&clinicId={clinic_id}&minutes={minutes}"
        for i in item_ids:
            q += f"&treatmentItemIds={i}"
        st, slots = call(base, "GET", q, token=token)
        if st not in (200, 201):
            return []
        return slots or []

    # 复用模式下档案数是固定的：先按 1~5 随机出一组每日人数，再增减到正好用完，
    # 这样既保留随机波动，又不会前半段吃光、月底几天断档
    day_counts = None
    if id_pool:
        day_counts = [random.randint(args.min, args.max) for _ in days]
        total = sum(day_counts)
        while total != len(id_pool):
            if total > len(id_pool):
                cand = [i for i, v in enumerate(day_counts) if v > args.min]
                if not cand:
                    break
                i = random.choice(cand)
                day_counts[i] -= 1
                total -= 1
            else:
                cand = [i for i, v in enumerate(day_counts) if v < args.max]
                if not cand:
                    break
                i = random.choice(cand)
                day_counts[i] += 1
                total += 1

    for idx, day in enumerate(days):
        want = day_counts[idx] if day_counts else random.randint(args.min, args.max)
        made = 0
        plans = []
        for _ in range(want):
            person = new_person()
            if person is None:
                break
            clinic = pick_clinic()
            item_ids = random.sample(active_items, 1) if active_items else []
            if len(active_items) >= 2 and random.random() < 0.25:
                item_ids = random.sample(active_items, 2)
            minutes = random.choice([30, 30, 30, 30, 60])
            channel = random.choices(["电话", "到店", "小程序"], weights=[4, 3, 3])[0]

            slots = fetch_slots(day, clinic["clinicId"], item_ids, minutes)
            if not slots and item_ids:
                # 该日该诊所没有满足这项资质的牙医时，退化成不指定治疗需求
                slots = fetch_slots(day, clinic["clinicId"], [], minutes)
                item_ids = []
            if not slots:
                for alt in open_clinics:
                    if alt["clinicId"] == clinic["clinicId"]:
                        continue
                    slots = fetch_slots(day, alt["clinicId"], [], minutes)
                    if slots:
                        clinic = alt
                        item_ids = []
                        break
            if not slots:
                plan = {"skip": True, "person": person["fullName"]}
                plans.append(plan)
                continue
            plans.append({"skip": False, "person": person, "clinic": clinic,
                          "item_ids": item_ids, "minutes": minutes,
                          "channel": channel, "slots": slots})

        if args.dry_run:
            print(f"{day}  计划 {len([p for p in plans if not p['skip']])} 人"
                  f"（缺时段跳过 {len([p for p in plans if p['skip']])} 人）")
            per_day.append((day, 0))
            continue

        used_slots = set()
        for plan in plans:
            if plan["skip"]:
                continue
            available = [s for s in plan["slots"]
                         if (s["employeeId"], s["start"]) not in used_slots]
            if not available:
                continue
            # 优先挑还没被本次占用的、时间靠前的 2/3 里随机，避免全挤在最后
            available.sort(key=lambda s: s["start"])
            pool = available[: max(1, int(len(available) * 0.7))]
            slot = random.choice(pool)

            p = plan["person"]
            if p.get("existing"):
                pid = p["patientId"]
                p["fullName"] = f"#{pid}"
            else:
                body = {"fullName": p["fullName"], "phone": p["phone"], "gender": p["gender"],
                        "birthDate": p["birthDate"], "email": None, "address": None,
                        "emergencyContactName": None, "emergencyContactPhone": None,
                        "note": "演示预约数据", "allowDuplicate": False, "allergies": []}
                st, res = call(base, "POST", "/api/patients", body, token)
                # 建档成功码是 201 Created，别只认 200
                if st not in (200, 201):
                    skipped.append((day, p["fullName"], f"建档 {st} {res}"))
                    continue
                pid = res["patientId"]
                patient_total += 1

            appt = {"patientId": pid, "clinicId": plan["clinic"]["clinicId"],
                    "employeeId": slot["employeeId"], "appointmentTime": slot["start"],
                    "expectedMinutes": plan["minutes"], "channel": plan["channel"],
                    "treatmentItemIds": plan["item_ids"], "note": "演示预约数据"}

            ok = False
            for attempt in range(3):
                st, res = call(base, "POST", "/api/appointments", appt, token)
                if st in (200, 201):
                    a = res.get("appointment", res) if isinstance(res, dict) else {}
                    print(f"{day}  {p['fullName']:<4s} {slot['start'][11:16]}  "
                          f"{slot.get('dentistName','?')}  {plan['channel']}  {a.get('appointmentNo','?')}")
                    used_slots.add((slot["employeeId"], slot["start"]))
                    created_total += 1
                    made += 1
                    ok = True
                    break
                if st == 409:  # 时段被占，换一个
                    fresh = fetch_slots(day, plan["clinic"]["clinicId"], plan["item_ids"], plan["minutes"])
                    fresh = [s for s in fresh if (s["employeeId"], s["start"]) not in used_slots]
                    if not fresh:
                        break
                    slot = random.choice(fresh)
                    appt["employeeId"] = slot["employeeId"]
                    appt["appointmentTime"] = slot["start"]
                    continue
                skipped.append((day, p["fullName"], f"下单 {st} {res}"))
                break
            if not ok:
                skipped.append((day, p["fullName"], "时段被占，三次重试未成"))

        per_day.append((day, made))

    if args.dry_run:
        print("\n（dry-run，未写入任何数据）")
        return

    print("\n" + "-" * 60)
    for day, n in per_day:
        print(f"{day}  {n} 条")
    print("-" * 60)
    print(f"合计：{len(days)} 天，新增 {created_total} 条预约、{patient_total} 位患者")

    # 回查校验：逐日统计系统里当天的预约总数
    print("\n回查（系统内当天预约总数）：")
    for day, _ in per_day:
        st, rows = call(base, "GET", f"/api/appointments?date={day.isoformat()}", token=token)
        if st == 200:
            print(f"  {day}  {len(rows)} 条")
        else:
            print(f"  {day}  查询失败 {st}")

    if skipped:
        print("\n未成功：")
        for day, who, why in skipped:
            print(f"  {day} {who} {why}")


if __name__ == "__main__":
    main()
