#!/usr/bin/env python3
"""Kirim satu notifikasi FCM ketika batch aktif siap dipanen."""

from datetime import date, datetime, timedelta, timezone

import firebase_admin
from firebase_admin import credentials, db, messaging


DATABASE_URL = (
    "https://ptc-smard-sistem-default-rtdb."
    "asia-southeast1.firebasedatabase.app/"
)
TOPIC = "hydrosmart_panen"
WITA = timezone(timedelta(hours=8))


def _as_number(value):
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def _parse_date(value):
    if not value:
        return None
    try:
        return date.fromisoformat(str(value)[:10])
    except ValueError:
        return None


def _prediction_is_ready(prediction, today):
    estimated_date = _parse_date(
        prediction.get("estimatedHarvestDate", prediction.get("tanggal_panen"))
    )
    if estimated_date is not None and estimated_date <= today:
        return True

    day_index = _as_number(prediction.get("dayIndex", prediction.get("hari_ke")))
    harvest_day = _as_number(
        prediction.get("estimatedHarvestDay", prediction.get("estimasi_hari"))
    )
    return day_index is not None and harvest_day is not None and day_index >= harvest_day


def _batch_is_ready(batch, today):
    start_epoch = _as_number(batch.get("mulai"))
    if start_epoch is None:
        return False
    start_date = datetime.fromtimestamp(start_epoch, tz=WITA).date()
    target_days = _as_number(batch.get("target_hari_panen")) or 25
    return (today - start_date).days >= target_days


def main():
    if not firebase_admin._apps:
        firebase_admin.initialize_app(
            credentials.Certificate("serviceAccountKey.json"),
            {"databaseURL": DATABASE_URL},
        )

    root = db.reference("hydrosmart")
    batch = root.child("batch/aktif").get()
    if not isinstance(batch, dict):
        print("Tidak ada batch aktif.")
        return
    if batch.get("status") != "berjalan":
        print("Batch aktif tidak berstatus berjalan.")
        return
    if batch.get("notif_panen_terkirim") is True:
        print("Notifikasi panen sudah pernah dikirim untuk batch ini.")
        return

    today = datetime.now(WITA).date()
    prediction = root.child("prediksi/terbaru").get()
    if isinstance(prediction, dict):
        ready = _prediction_is_ready(prediction, today)
    else:
        ready = _batch_is_ready(batch, today)

    if not ready:
        print("Tanaman belum siap panen.")
        return

    messaging.send(
        messaging.Message(
            topic=TOPIC,
            notification=messaging.Notification(
                title="Waktunya Panen!",
                body="Tanaman HydroSmart Anda telah siap dipanen.",
            ),
            data={"type": "harvest_ready"},
        )
    )
    root.child("batch/aktif/notif_panen_terkirim").set(True)
    print("Notifikasi panen berhasil dikirim.")


if __name__ == "__main__":
    main()