From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 29 Dec 2026 16:40:48 +0800
Subject: [PATCH] iio: accel: kionix-kx022a: Check for FIFO status read
 errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-kx022a-fifo-status-error-v1-1-0e7212757de6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAA9yM2sC/3WMQQrCMBBFr1Jm7UA72IBeRVxM0omNQiIzbSmU3
 t1G1y7f5/23gYkmMbg2G6gsyVLJB3SnBsLI+SGYhoOBWnId0QVfa0vEGFMsaBNPs6GoFsW+6wd
 /dj1TdHDc3yoxrd/07f5jm/1TwlR71fBsgl45h7FOf8vVg33/ACOhiHisAAAA
X-Change-ID: 20261229-kx022a-fifo-status-error-515db465a2f6
To: Matti Vaittinen <mazziesaccount@gmail.com>, 
 Jonathan Cameron <jic23@kernel.org>
Cc: Mehdi Djait <mehdi.djait@linux.intel.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, Andy Shevchenko <andy@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798533647; l=1820;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=qEXNm/armfssAuizzr9a2MQpgxtpoAV29gv4qZKIow4=;
 b=Cdfn8rIrSC4bXO63+WbI5vBkVukZfmMHoOkXQss+ZYetNz50mTNfecqQC6cqnKEN4bUrYHNVq
 QmZyRlfFFBpDbTZntjZ9qx5cYSrEvkrANyIJjI9FMLOA4GbpVvYBXiE
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

get_fifo_bytes_available() returns a negative error code when the buffer
status read fails, but __kx022a_fifo_flush() uses the value as a byte
count. With -ENXIO, for example after a missing ACK on I2C, the sample
count becomes -1. The comparison with the unsigned number of requested
samples then sets the count to that number, which can exceed the FIFO
length.

If the next transfer works, a non-blocking read of 44 samples from a
KX022A can write 264 bytes into the 258 bytes of fifo_buffer.

Return the error, as the driver did before the status read was moved
into a callback.

Fixes: 774c3fabc9ff ("iio: accel: kionix-kx022a: Add a function to retrieve number of bytes in buffer")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/accel/kionix-kx022a.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/iio/accel/kionix-kx022a.c b/drivers/iio/accel/kionix-kx022a.c
index a132af87fb5e..77cae979dad4 100644
--- a/drivers/iio/accel/kionix-kx022a.c
+++ b/drivers/iio/accel/kionix-kx022a.c
@@ -789,6 +789,8 @@ static int __kx022a_fifo_flush(struct iio_dev *idev, unsigned int samples,
 	int ret, i;
 
 	fifo_bytes = data->chip_info->get_fifo_bytes_available(data);
+	if (fifo_bytes < 0)
+		return fifo_bytes;
 
 	if (fifo_bytes % KX022A_FIFO_SAMPLES_SIZE_BYTES)
 		dev_warn(data->dev, "Bad FIFO alignment. Data may be corrupt\n");

---
base-commit: 319efe8b5c29fc5ebdd095e9e2727b2b2ce3666d
change-id: 20261229-kx022a-fifo-status-error-515db465a2f6

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

