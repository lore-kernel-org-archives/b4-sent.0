From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 22:19:11 +0000
Subject: [PATCH 2/2] drbd: reject an online verify request when no
 verify-alg is set
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-drbd-peer-checks-v1-2-b3f9fec9a6f7@jamessawyer.co.uk>
References: <20270101-drbd-peer-checks-v1-0-b3f9fec9a6f7@jamessawyer.co.uk>
In-Reply-To: <20270101-drbd-peer-checks-v1-0-b3f9fec9a6f7@jamessawyer.co.uk>
To: Philipp Reisner <philipp.reisner@linbit.com>, 
 Lars Ellenberg <lars.ellenberg@linbit.com>, 
 =?utf-8?q?Christoph_B=C3=B6hmwalder?= <christoph.boehmwalder@linbit.com>, 
 Jens Axboe <axboe@kernel.dk>
Cc: drbd-dev@lists.linux.dev, linux-block@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798841952; l=1487;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=8V3PARLOCclF6TQ3ggKL5jCgffv2yJF7ZkU5PXYCAfU=;
 b=vLxxqy2qz/6ZE9K+hFNPSyravZ1xLgRbVquAooSnA7ZYM9FFIP/9/+6TD1vXUEM2NGA5MkfB+
 NoP02UqLiEVC/encpyHqO6FpfaEsE9Jqtql7nkGojCX7bg2Hda7YoHQ
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

P_OV_REQUEST makes the worker compute a digest with the verify-alg of
the connection. It is optional and not set by default. In that case
w_e_end_ov_req() passes a NULL tfm to crypto_shash_digestsize() and the
worker dies. The resource then cannot connect or disconnect until the
next reboot.

Check for the algorithm in receive_DataRequest() and drop the
connection if there is none.

Tested on arm64 with KASAN and on x86_64 with v7.0: the request now only
drops the connection. On arm64, a verify request still gets its reply
when verify-alg is set.

Fixes: b411b3637fa7 ("The DRBD driver")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/block/drbd/drbd_receiver.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/block/drbd/drbd_receiver.c b/drivers/block/drbd/drbd_receiver.c
index 57ff22a3f1b79..48636c277f721 100644
--- a/drivers/block/drbd/drbd_receiver.c
+++ b/drivers/block/drbd/drbd_receiver.c
@@ -2757,6 +2757,11 @@ static int receive_DataRequest(struct drbd_connection *connection, struct packet
 		break;
 
 	case P_OV_REQUEST:
+		if (!connection->verify_tfm) {
+			drbd_err(device, "peer requested online verify, but no verify-alg is configured\n");
+			goto out_free_e;
+		}
+
 		if (device->ov_start_sector == ~(sector_t)0 &&
 		    peer_device->connection->agreed_pro_version >= 90) {
 			unsigned long now = jiffies;

-- 
2.98.0

