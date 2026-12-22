From: Bin Luo <luob87709@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, Nuno Sa <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, linux-iio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH] iio: buffer: protect iio_buffer_flush_hwfifo() with
 info_exist_lock
Date: Tue, 22 Dec 2026 19:11:01 +0800
Message-ID: <20261222111101.389-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797937861; l=2646;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=MyaYM+wpxTztl9APNnxfNPh0LLsShuC9mRR9erX1lIM=;
 b=NtePg60jfVgbWqAqfkPPr5u6LaadP7zUSqiyfbVuV/fjeU+4C4iXMdAJ13McyuRBqOuVT30T7
 wHAeHEihFf8DB2HskMZAT3sl3BwtTBGkkWdBWA++TC9gH5g0zoqjU4+
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

iio_device_unregister() disables all buffers and sets indio_dev->info to
NULL under iio_dev_opaque->info_exist_lock so that open file descriptors
cannot invoke driver callbacks after device removal.

However, iio_buffer_read() calls iio_buffer_ready() ->
iio_buffer_flush_hwfifo() without holding info_exist_lock. Even though
iio_buffer_ready() performs a lockless check on indio_dev->info and
iio_buffer_is_active(buf), a concurrent iio_device_unregister() can clear
indio_dev->info right before iio_buffer_flush_hwfifo() dereferences
indio_dev->info->hwfifo_flush_to_buffer:

  KASAN: null-ptr-deref in range [0x00000000000000a0-0x00000000000000a7]
  RIP: 0010:iio_buffer_ready+0x1e2/0x2b0
  Call Trace:
   iio_buffer_read+0x2ec/0x6c0
   vfs_read+0x16e/0xb70
   ksys_read+0xf4/0x1c0

For drivers that implement .hwfifo_flush_to_buffer, the same race also
allows the callback to run concurrently with buffer disable or after
iio_device_unregister() has returned and driver teardown has proceeded.

Serialize iio_buffer_flush_hwfifo() with info_exist_lock, checking that
indio_dev->info and its hwfifo_flush_to_buffer callback are still present
and that the buffer is still active under the lock.

iio_buffer_flush_hwfifo() is only reached from iio_buffer_read() in process
context with no locks held (iio_buffer_poll() passes to_flush = 0 and never
calls it), and driver hwfifo_flush_to_buffer callbacks only take
driver-private locks already nested under info_exist_lock.

Fixes: f4f4673b7535 ("iio: add support for hardware fifo")
Fixes: c6f67a1f55a7 ("iio: allow userspace to flush the hwfifo with non-blocking reads")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/iio/industrialio-buffer.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/industrialio-buffer.c b/drivers/iio/industrialio-buffer.c
index 4294101..1a5277f 100644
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


