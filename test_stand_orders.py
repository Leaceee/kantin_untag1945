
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
        with urllib.request.urlopen(req) as res:
            result = json.load(res)

    except urllib.error.HTTPError as e:
        result = json.load(e)

    if not result.get("success"):
        raise SystemExit(result.get("message"))

    return result["data"]


username = input("Username stand: ")
password = getpass("Password stand: ")

session = api("login", {
    "username": username,
    "password": password
})

if session["role"] != "stand":
    raise SystemExit("Gunakan akun stand.")

token = session["token"]

profile = api("stand_get_profile", token=token)

print("\nLOGIN BERHASIL")
print("STAND:", profile["name"])

orders = api("stand_get_orders", token=token)

print("\nDAFTAR PESANAN:")

for order in orders:
    print(
        order["id"],
        "-",
        order["code"],
        "-",
        order["customer_name"],
        "-",
        order["status"]
    )

if not orders:
    raise SystemExit("Belum ada pesanan lunas.")

order_id = int(input("\nMasukkan Stand Order ID: "))

detail = api("stand_get_order_detail", {
    "stand_order_id": order_id
}, token)

print("\nDETAIL PESANAN:")
print(json.dumps(detail, indent=2))

transitions = {
    "pending": "processing",
    "processing": "ready",
    "ready": "completed"
}

while detail["status"] in transitions:

    new_status = transitions[detail["status"]]

    confirm = input(
        f"\nUbah status ke {new_status}? (y/n): "
    )

    if confirm.lower() != "y":
        break

    detail = api("stand_update_order_status", {
        "stand_order_id": order_id,
        "status": new_status
    }, token)

    print("STATUS BERHASIL:", detail["status"])

summary = api(
    "stand_get_order_summary",
    token=token
)

print("\nRINGKASAN PESANAN:")
print(json.dumps(summary, indent=2))
