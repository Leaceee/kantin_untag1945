
import json
import uuid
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
        headers={
            "Content-Type": "application/json"
        }
    )

    try:
        with urllib.request.urlopen(
            req, timeout=20
        ) as res:
            result = json.load(res)

    except urllib.error.HTTPError as e:
        result = json.load(e)

    if not result.get("success"):
        raise SystemExit(result.get("message"))

    return result["data"]


session = api("login", {
    "username": input("Username mahasiswa: "),
    "password": getpass("Password: ")
})

if session["role"] != "mahasiswa":
    raise SystemExit("Gunakan akun mahasiswa.")

token = session["token"]

menus = api(
    "get_menu",
    token=token
)

if not menus:
    raise SystemExit("Tidak ada produk tersedia.")

print("\nDAFTAR PRODUK:")

for item in menus:
    print(
        item["id"],
        item["name"],
        "- Rp", item["price"]
    )

product_id = int(input("\nPilih ID produk: "))
qty = int(input("Jumlah: "))

if qty < 1:
    raise SystemExit("Jumlah tidak valid.")

confirm = input(
    "Buat pesanan cash testing? (y/n): "
)

if confirm.lower() != "y":
    raise SystemExit("Dibatalkan.")

order = api("checkout_order", {
    "checkout_key": uuid.uuid4().hex,
    "order": {
        "customer_name": session["name"],
        "nim": "TESTING",
        "pickup_time": "12:00",
        "payment_method": "cash",
        "note": "Testing halaman kasir Flutter"
    },
    "items": [
        {
            "product_id": product_id,
            "qty": qty,
            "option_label": ""
        }
    ]
}, token)

print("\nPESANAN BERHASIL DIBUAT")
print(json.dumps(order, indent=2))

print("\nSilakan buka menu Kasir pada aplikasi admin.")
