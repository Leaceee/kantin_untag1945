import json
import urllib.request
import urllib.error
from getpass import getpass

url = "http://127.0.0.1/kantin_online/api.php"


def api(payload):
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"}
    )

    try:
        with urllib.request.urlopen(req) as res:
            return json.load(res)
    except urllib.error.HTTPError as e:
        return json.load(e)


username = input("Username mahasiswa: ")
password = getpass("Password mahasiswa: ")

login = api({
    "action": "login",
    "username": username,
    "password": password
})

if not login.get("success"):
    raise SystemExit(login.get("message"))

token = login["data"]["token"]

print("\nLOGIN BERHASIL")

order_id = int(input("ORDER ID sebelumnya: "))

result = api({
    "action": "customer_check_payment",
    "order_id": order_id,
    "token": token
})

print("\nHASIL PEMBAYARAN:")
print(json.dumps(result, indent=2))
