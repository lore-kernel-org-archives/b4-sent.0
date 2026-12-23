From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH ath-next 0/2] wifi: ath12k: fix the TX retry and TX failed
 counters of a station
Date: Wed, 23 Dec 2026 10:11:08 -0600
Message-Id: <20261223-b4-ath12k-tx-retry-failed-counters-v1-0-62da6b1a6dfe@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJzyK2sC/yWNQQ7CMAwEv1L5jCXiVhz4CuKQJg41oBQ5Lgqq+
 vcGOI5WO7NCYRUucO5WUH5LkTk3cIcOwuTzjVFiY6AjnRxRj+OA3iZHD7SKyqYfTF6eHDHMSzb
 WgoOPKVCMnIKHJnopJ6m/yAXaGTNXg+t/Kct452DfBmzbDgHqiuqQAAAA
X-Change-ID: 20261223-b4-ath12k-tx-retry-failed-counters-4adfc2ddefca
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Sarika Sharma <sarika.sharma@oss.qualcomm.com>, 
 Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798042268; l=1889;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=AQnhDo+XNSo6au6ooS/S90MIYyo6ZUVeWBArVfssFzw=;
 b=QKeyPnbYHbGx5h2v+2dEFBu/HIAVKrDqbe2rYQ/wuJR+QVITa6O1f/kZv+RTdKajm86IznF8p
 Cm6wUE3NUWiDGzM9/kGL6dYXat0vgAhXSD6OUbrUrVR6dlSN1SVrc+k
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath12k reports the MPDUs it has to send again as "tx failed", and next
to nothing as "tx retries". It also leaves out the MPDUs of PPDUs that
the station did not answer, and the frames that were given up. Tools
that read these counters see failures on a good link and nothing on a
bad one.

Patch 1 makes "tx retries" the number of MPDUs that were not
acknowledged. It then matches the firmware's own count. Patch 2 makes
"tx failed" the number of frames that were given up.

In the 6 GHz downloads with the old code, 42 to 59 percent of the
unacknowledged MPDUs were in PPDUs with a response timeout, nearly all
of them without an ACK or BA status. No PPDU was counted twice in these
tests: the sum over all reports is within 2 of the firmware's count.

Tested on an access point with an IPQ9574 and three QCN9274 radios
running OpenWrt with Linux 6.18 and ath12k from backports 7.2, which has
1635ecc61a24. The tested module also counted the TX completion codes. On
ath-next this is compile-tested only (x86_64, W=1, after each patch).

Not tested: MLO stations, and MU transmissions with a delayed BA. The
first report of such a PPDU, without its result, is skipped as before.

---
Christopher Griffin (2):
      wifi: ath12k: report unacknowledged MPDUs as TX retries
      wifi: ath12k: count frames that were given up as TX failed

 drivers/net/wireless/ath/ath12k/dp_htt.c      | 39 ++++++++++++++++++---------
 drivers/net/wireless/ath/ath12k/dp_peer.h     |  4 +--
 drivers/net/wireless/ath/ath12k/mac.c         |  8 +++---
 drivers/net/wireless/ath/ath12k/wifi7/dp_tx.c | 17 ++++++++++++
 4 files changed, 50 insertions(+), 18 deletions(-)
---
base-commit: 6c17058df51333bde765894cdb421862187d8c9d
change-id: 20261223-b4-ath12k-tx-retry-failed-counters-4adfc2ddefca

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

