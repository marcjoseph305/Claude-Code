"""
Generate Apple Health XML files for import into the iOS/macOS Health app.

Import steps:
  macOS : open export.xml  (Health app picks it up automatically)
  iPhone: AirDrop, iCloud Drive, or email the .xml file → tap to open in Health
"""

import datetime
import xml.etree.ElementTree as ET
from xml.dom import minidom


_DOCTYPE = (
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    "<!DOCTYPE HealthData [\n"
    '<!ATTLIST Record sourceName    CDATA #REQUIRED>\n'
    '<!ATTLIST Record sourceVersion CDATA #IMPLIED>\n'
    '<!ATTLIST Record type          CDATA #REQUIRED>\n'
    '<!ATTLIST Record unit          CDATA #REQUIRED>\n'
    '<!ATTLIST Record creationDate  CDATA #IMPLIED>\n'
    '<!ATTLIST Record startDate     CDATA #REQUIRED>\n'
    '<!ATTLIST Record endDate       CDATA #REQUIRED>\n'
    '<!ATTLIST Record value         CDATA #IMPLIED>\n'
    "]>\n"
)

_DATE_FMT = "%Y-%m-%d %H:%M:%S +0000"


def _fmt(dt_str: str | None) -> str:
    """Convert a Garmin local timestamp string to Apple Health date format."""
    if not dt_str:
        return datetime.datetime.utcnow().strftime(_DATE_FMT)
    for fmt in ("%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S", "%Y-%m-%d"):
        try:
            dt = datetime.datetime.strptime(dt_str, fmt)
            return dt.strftime(_DATE_FMT)
        except ValueError:
            continue
    return dt_str


def hrv_to_apple_health_xml(hrv_records: list[dict], output_path: str = "garmin_hrv.xml") -> str:
    """
    Convert a list of Garmin HRV dicts (from GarminClient.get_hrv) into an
    Apple Health XML file and write it to *output_path*.

    Each record in hrv_records should be a dict with keys:
      date, last_night_avg_ms, start_time_local, end_time_local, readings (list)

    Returns the output path.
    """
    now = datetime.datetime.utcnow().strftime(_DATE_FMT)

    root = ET.Element("HealthData", locale="en_US")
    ET.SubElement(root, "ExportDate", value=now)
    ET.SubElement(
        root,
        "Me",
        HKCharacteristicTypeIdentifierDateOfBirth="",
        HKCharacteristicTypeIdentifierBiologicalSex="",
        HKCharacteristicTypeIdentifierBloodType="",
        HKCharacteristicTypeIdentifierFitzpatrickSkinType="",
    )

    records_added = 0

    for hrv in hrv_records:
        if hrv.get("error"):
            continue

        start = _fmt(hrv.get("start_time_local"))
        end = _fmt(hrv.get("end_time_local"))

        # One summary record per night (SDNN average for the sleep window)
        avg = hrv.get("last_night_avg_ms")
        if avg is not None:
            ET.SubElement(
                root,
                "Record",
                type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN",
                sourceName="Garmin Connect",
                sourceVersion="1.0",
                unit="ms",
                creationDate=now,
                startDate=start,
                endDate=end,
                value=str(float(avg)),
            )
            records_added += 1

        # Individual 5-min readings (granular HRV samples)
        for reading in hrv.get("readings", []):
            hrv_ms = reading.get("hrv_ms")
            t = _fmt(reading.get("time"))
            if hrv_ms is not None:
                ET.SubElement(
                    root,
                    "Record",
                    type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN",
                    sourceName="Garmin Connect",
                    sourceVersion="1.0",
                    unit="ms",
                    creationDate=now,
                    startDate=t,
                    endDate=t,
                    value=str(float(hrv_ms)),
                )
                records_added += 1

    # minidom for pretty-printing, then prepend the DOCTYPE
    raw_xml = ET.tostring(root, encoding="unicode")
    pretty = minidom.parseString(raw_xml).toprettyxml(indent="  ")
    # minidom adds its own <?xml?> header; strip it — we prepend the DOCTYPE block instead
    body = "\n".join(pretty.split("\n")[1:])
    full_xml = _DOCTYPE + body

    with open(output_path, "w", encoding="utf-8") as f:
        f.write(full_xml)

    return output_path, records_added
