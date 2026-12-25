import json
import logging
import os
import uuid

from datetime import datetime, timezone

import boto3
from botocore.exceptions import ClientError

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)

logger = logging.getLogger(__name__)


def generate_report():
    return {
        "reportId": str(uuid.uuid4()),
        "generatedAt": datetime.now(
            timezone.utc
        ).isoformat(),
        "dataClassification": "Synthetic",
        "transactions": [
            {
                "transactionId": str(uuid.uuid4()),
                "amount": 100,
                "status": "reconciled"
            },
            {
                "transactionId": str(uuid.uuid4()),
                "amount": 250,
                "status": "pending"
            }
        ]
    }


def main():
    bucket = os.environ["REPORT_BUCKET"]
    region = os.getenv("AWS_REGION", "us-east-1")

    s3 = boto3.client("s3", region_name=region)

    report = generate_report()

    key = (
        "reports/"
        f"{report['reportId']}.json"
    )

    try:
        s3.put_object(
            Bucket=bucket,
            Key=key,
            Body=json.dumps(report).encode("utf-8"),
            ContentType="application/json"
        )

        logger.info(
            "reconciliation_report_uploaded report_id=%s",
            report["reportId"]
        )

    except ClientError as error:
        logger.error(
            "report_upload_failed error_code=%s",
            error.response["Error"]["Code"]
        )
        raise SystemExit(1)


if __name__ == "__main__":
    main()