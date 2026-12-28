
import json
import urllib.request
import urllib.error
from getpass import getpass

url = "http://127.0.0.1/kantin_online/api.php"


def api(action, data=None, token=None):

    payload = {
        "action": action,
        **(data or {})
    }

    if token:
        payload["token"] = token

    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"}
    )

    try:
        with urllib.request.urlopen(req, timeout=20) as res:
            result = json.load(res)

    except urllib.error.HTTPError as e:
        result = json.load(e)

    if not result.get("success"):
        raise SystemExit(result.get("message"))

    return result["data"]


username = input("Username: ")
password = getpass("Password: ")

session = api("login", {
    "username": username,
    "password": password
})

token = session["token"]
role = session["role"]

print("\nLOGIN BERHASIL")
print("ROLE:", role)

period = input(
    "Periode (today/week/month): "
).strip() or "today"


if role == "stand":

    report = api(
        "stand_get_finance",
        {"period": period},
        token
    )

    print("\nLAPORAN KEUANGAN STAND:")
    print(json.dumps(report, indent=2))

    settlements = api(
        "stand_get_settlements",
        token=token
    )

    print("\nRIWAYAT PENCAIRAN:")
    print(json.dumps(settlements, indent=2))


elif role == "admin":

    report = api(
        "admin_get_finance",
        {"period": period},
        token
    )

    print("\nLAPORAN SELURUH STAND:")
    print(json.dumps(report["summary"], indent=2))

    print("\nPENDAPATAN SETIAP STAND:")

    for stand in report["stands"]:

        finance = stand["finance"]

        print(
            stand["id"],
            stand["name"],
            "- Omzet:", finance["gross_sales"],
            "- Siap dicairkan:",
            finance["available_settlement"]
        )

    print("\n1. Lihat riwayat pencairan")
    print("2. Buat pencairan")
    print("3. Konfirmasi pencairan")
    print("0. Keluar")

    choice = input("\nPilih menu: ")

    if choice == "1":

        result = api(
            "admin_get_settlements",
            token=token
        )

        print(json.dumps(result, indent=2))

    elif choice == "2":

        stand_id = int(input("ID Stand: "))

        confirm = input(
            "Buat pencairan data testing? (y/n): "
        )

        if confirm.lower() != "y":
            raise SystemExit("Dibatalkan.")

        result = api(
            "admin_create_settlement",
            {
                "stand_id": stand_id,
                "period": period
            },
            token
        )

        print(json.dumps(result, indent=2))

    elif choice == "3":

        settlement_id = int(
            input("Settlement ID: ")
        )

        method = input(
            "Metode (cash/bank_transfer): "
        )

        confirm = input(
            "Konfirmasi penyerahan dana testing? (y/n): "
        )

        if confirm.lower() != "y":
            raise SystemExit("Dibatalkan.")

        result = api(
            "admin_confirm_settlement",
            {
                "settlement_id": settlement_id,
                "payment_method": method,
                "note": "Pengujian pencairan dana"
            },
            token
        )

        print(json.dumps(result, indent=2))

else:

    print("Akun tidak memiliki akses keuangan.")
