From: Bin Luo <luob87709@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-iio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2] iio: buffer: protect iio_buffer_flush_hwfifo() with
 info_exist_lock
Date: Thu, 24 Dec 2026 12:07:58 +0800
Message-ID: <20261224040758.475-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798085278; l=2180;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=yZheReTk0q+6QE+DOFrWGu2UV1YZzyx3K0K83p0ErGo=;
 b=Mc3HPycdY3tfdUXy6bjZV5hvAUVoEW1JDGMyoJAvrFr0W2wNhf4w1BN1B+EBTVCPh1FRDtMjd
 OXFxYMGNHceAXfA5nCZ1hrNnQBTNjhQJ6hwLaKw1nVEX9WVhsbVdQeG
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

iio_device_unregister() disables buffers and clears indio_dev->info
under info_exist_lock, but iio_buffer_flush_hwfifo() dereferences
indio_dev->info->hwfifo_flush_to_buffer without holding that lock.
A concurrent device removal during iio_buffer_read() can clear
indio_dev->info right before that dereference and cause a NULL pointer
dereference in iio_buffer_ready(), or invoke the flush callback while
teardown is in progress.

Take info_exist_lock in iio_buffer_flush_hwfifo() and check that
indio_dev->info, hwfifo_flush_to_buffer, and iio_buffer_is_active()
are still valid before calling the driver callback.

Fixes: f4f4673b7535 ("iio: add support for hardware fifo")
Fixes: c6f67a1f55a7 ("iio: allow userspace to flush the hwfifo with non-blocking reads")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Rewrite the commit message to be shorter and clearer.
- Summarize the prior mailing-list check below the cut line (Andy).

Prior list check: searched lore.kernel.org/linux-iio for info_exist_lock
fixes; previous patches touched iio_disable_all_buffers() and inkern.c,
and none touched iio_buffer_flush_hwfifo(). Verified the race is still
present on iio/fixes-togreg and iio/testing.

 drivers/iio/industrialio-buffer.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/industrialio-buffer.c b/drivers/iio/industrialio-buffer.c
index 87a16d0..db7cf6a 100644
--- a/drivers/iio/industrialio-buffer.c
+++ b/drivers/iio/industrialio-buffer.c
@@ -82,9 +82,15 @@ static size_t iio_buffer_data_available(struct iio_buffer *buf)
 static int iio_buffer_flush_hwfifo(struct iio_dev *indio_dev,
 				   struct iio_buffer *buf, size_t required)
 {
-	if (!indio_dev->info->hwfifo_flush_to_buffer)
+	struct iio_dev_opaque *iio_dev_opaque = to_iio_dev_opaque(indio_dev);
+
+	guard(mutex)(&iio_dev_opaque->info_exist_lock);
+	if (!indio_dev->info || !indio_dev->info->hwfifo_flush_to_buffer)
 		return -ENODEV;
 
+	if (!iio_buffer_is_active(buf))
+		return 0;
+
 	return indio_dev->info->hwfifo_flush_to_buffer(indio_dev, required);
 }
 
-- 
2.43.0


