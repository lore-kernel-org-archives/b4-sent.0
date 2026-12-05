From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 01:03:39 +0800
Subject: [PATCH] iio: accel: adxl345: prevent FIFO buffer overflow in
 adxl345_fifo_transfer()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-adxl345-fifo-entries-v1-1-eb78a5a685d2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOpDFGsC/22MQQrCMBBFr1Jm7UAzsQG9irhIphM7IqkkVQqld
 zfRrcv3+e9tUCSrFDh3G2R5a9E5VTCHDnjy6SaoY2Wgnpyh3qEf14c9Dhg1zihpaTayOB6siZZ
 OBFV9Zom6frOX64/LK9yFl9Zqj+CLYMg+8dSmv9X2gX3/AAhLJyykAAAA
X-Change-ID: 20261206-adxl345-fifo-entries-ce6c531f3292
To: Jonathan Cameron <jic23@kernel.org>
Cc: Lothar Rubusch <l.rubusch@gmail.com>, linux-iio@vger.kernel.org, 
 David Lechner <dlechner@baylibre.com>, linux@analog.com, 
 Andy Shevchenko <andy@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490218; l=2354;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=5PGDXG8KfIwuebTr4Yw4hFqmMxYvF4DfyqlpoKDWaH0=;
 b=uahu4jE4DLgajDXFCmAE8gxxKTtDevkakL7BbhVjVAJig1zQ0xPPFPNNruuIcfpUbT30o9MOu
 N8h2/5JD8cxC5yrPWnKFzSjIEx2385kbTfkiDxLkxn0g5bslCVcaXX1
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adxl345_get_samples() returns the 6-bit entries field of FIFO_STATUS.
adxl345_fifo_transfer() then reads that many samples of three axes into
fifo_buf. The data sheet says that up to 33 entries are available, 32 in
the FIFO and one at the output filter. Because of missing parentheses,
fifo_buf has 97 elements instead of 99. Reading 33 samples writes four
bytes past it. A count above 33 needs a chip or bus that returns a value
it should not.

Size fifo_buf for 33 samples and return -EIO for a larger count, as was
done for adxl313 [1].

[1] https://lore.kernel.org/all/20261123075122.373060-3-lee@kernel.org/

Fixes: cf04212d1fe7 ("iio: accel: adxl345: add FIFO with watermark events")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under ASan. Not tested on hardware.

The entries field may only count the 32 entries stored in the FIFO. If
so, this is hardening only.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/accel/adxl345_core.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/accel/adxl345_core.c b/drivers/iio/accel/adxl345_core.c
index bbefe3aa5ed4..dccb1b3745cd 100644
--- a/drivers/iio/accel/adxl345_core.c
+++ b/drivers/iio/accel/adxl345_core.c
@@ -203,7 +203,7 @@ struct adxl345_state {
 	u32 tap_latent_us;
 	u32 tap_window_us;
 
-	__le16 fifo_buf[ADXL345_DIRS * ADXL345_FIFO_SIZE + 1] __aligned(IIO_DMA_MINALIGN);
+	__le16 fifo_buf[ADXL345_DIRS * (ADXL345_FIFO_SIZE + 1)] __aligned(IIO_DMA_MINALIGN);
 };
 
 static const struct iio_event_spec adxl345_events[] = {
@@ -1599,7 +1599,12 @@ static int adxl345_get_samples(struct adxl345_state *st)
 	if (ret)
 		return ret;
 
-	return FIELD_GET(ADXL345_REG_FIFO_STATUS_MSK, regval);
+	/* 32 FIFO entries plus 1 entry at the output filter */
+	ret = FIELD_GET(ADXL345_REG_FIFO_STATUS_MSK, regval);
+	if (ret > ADXL345_FIFO_SIZE + 1)
+		return -EIO;
+
+	return ret;
 }
 
 /**

---
base-commit: fba506008a5b548ad2708bc2765a039cb00a47ab
change-id: 20261206-adxl345-fifo-entries-ce6c531f3292

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

