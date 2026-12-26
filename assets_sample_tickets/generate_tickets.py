import os
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = r"C:\Users\user\Desktop\gestion_flotte_carburant\assets_sample_tickets"
os.makedirs(OUT_DIR, exist_ok=True)


def load_font(size, bold=False):
    candidates = [
        r"C:\Windows\Fonts\consolab.ttf" if bold else r"C:\Windows\Fonts\consola.ttf",
        r"C:\Windows\Fonts\courbd.ttf" if bold else r"C:\Windows\Fonts\cour.ttf",
        r"C:\Windows\Fonts\arialbd.ttf" if bold else r"C:\Windows\Fonts\arial.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


TICKETS = [
    {
        "filename": "ticket_carburant_1.png",
        "station": "STATION OASIS THIES",
        "address": "Route de Dakar, Thies",
        "tel": "Tel: 33 951 00 00",
        "ticket_no": "TICKET DE CAISSE N° 004821",
        "date_time": "14/12/2026     08:42",
        "bon": "BC-2026-0142",
        "vehicule": "Camion Actros",
        "plaque": "DK-4521-AB",
        "conducteur": "Ibrahima SOW",
        "km": "184 320 km",
        "pompe": "N 3",
        "produit": "GASOIL",
        "quantite": "85.00 L",
        "pu": "755 FCFA/L",
        "total": "64 175 FCFA",
        "paiement": "Carte flotte",
    },
    {
        "filename": "ticket_carburant_2.png",
        "station": "STATION HORIZON MBOUR",
        "address": "Avenue Caroline Faye, Mbour",
        "tel": "Tel: 33 957 11 22",
        "ticket_no": "TICKET DE CAISSE N° 017394",
        "date_time": "15/12/2026     14:15",
        "bon": "BC-2026-0157",
        "vehicule": "Camion Renault",
        "plaque": "DK-7712-EF",
        "conducteur": "Moussa FALL",
        "km": "251 604 km",
        "pompe": "N 1",
        "produit": "GASOIL",
        "quantite": "120.00 L",
        "pu": "755 FCFA/L",
        "total": "90 600 FCFA",
        "paiement": "Bon de carburant",
    },
    {
        "filename": "ticket_carburant_3.png",
        "station": "STATION TERANGA RUFISQUE",
        "address": "Route de Bargny, Rufisque",
        "tel": "Tel: 33 836 44 55",
        "ticket_no": "TICKET DE CAISSE N° 009267",
        "date_time": "16/12/2026     17:30",
        "bon": "BC-2026-0163",
        "vehicule": "Toyota Hilux",
        "plaque": "DK-8830-CD",
        "conducteur": "Awa DIALLO",
        "km": "96 750 km",
        "pompe": "N 5",
        "produit": "SUPER SANS PLOMB",
        "quantite": "42.30 L",
        "pu": "990 FCFA/L",
        "total": "41 877 FCFA",
        "paiement": "Especes",
    },
]


def draw_ticket(t):
    w, h = 680, 1000
    img = Image.new("RGB", (w, h), (247, 247, 244))
    draw = ImageDraw.Draw(img)

    f_title = load_font(30, bold=True)
    f_sub = load_font(20)
    f_body = load_font(22)
    f_bold = load_font(22, bold=True)
    f_total = load_font(30, bold=True)

    ink = (30, 30, 30)
    muted = (90, 90, 90)
    y = 48

    def center(text, font, color=ink, dy=34):
        nonlocal y
        bbox = draw.textbbox((0, 0), text, font=font)
        tw = bbox[2] - bbox[0]
        draw.text(((w - tw) / 2, y), text, font=font, fill=color)
        y += dy

    def rule(dy=24):
        nonlocal y
        draw.line((44, y, w - 44, y), fill=(120, 120, 120), width=2)
        y += dy

    center(t["station"], f_title, ink, 42)
    center(t["address"], f_sub, muted, 28)
    center(t["tel"], f_sub, muted, 34)
    rule(28)

    center(t["ticket_no"], f_bold, ink, 34)
    center(t["date_time"], f_body, ink, 42)

    rows = [
        ("Bon carb.:", t["bon"]),
        ("Vehicule :", t["vehicule"]),
        ("Plaque   :", t["plaque"]),
        ("Conducteur:", t["conducteur"]),
        ("Kilometrage:", t["km"]),
        ("Pompe    :", t["pompe"]),
    ]
    for label, val in rows:
        draw.text((54, y), label, font=f_body, fill=muted)
        draw.text((240, y), val, font=f_bold, fill=ink)
        y += 38

    y += 14
    rule(28)

    prod_rows = [
        ("Produit  :", t["produit"]),
        ("Quantite :", t["quantite"]),
        ("Prix unit.:", t["pu"]),
    ]
    for label, val in prod_rows:
        draw.text((54, y), label, font=f_body, fill=muted)
        draw.text((240, y), val, font=f_bold, fill=ink)
        y += 38

    y += 18
    rule(28)
    center(f"TOTAL : {t['total']}", f_total, (15, 45, 75), 52)
    rule(28)

    draw.text((54, y), f"Paiement : {t['paiement']}", font=f_body, fill=ink)
    y += 66
    center("Merci de votre visite", f_sub, muted, 28)
    center("Bonne route !", f_sub, muted, 44)

    # Code-barres décoratif
    x = 120
    pattern = [3, 1, 2, 1, 4, 2, 1, 3, 2, 2, 1, 4, 1, 2, 3, 1, 2, 2, 3, 1] * 3
    for i, bw in enumerate(pattern):
        if x > w - 120:
            break
        if i % 2 == 0:
            draw.rectangle((x, y, x + bw * 2, y + 64), fill=(25, 25, 25))
        x += bw * 2 + 2

    out_path = os.path.join(OUT_DIR, t["filename"])
    img.save(out_path)
    print(f"Generated {out_path}")


if __name__ == "__main__":
    for ticket in TICKETS:
        draw_ticket(ticket)
