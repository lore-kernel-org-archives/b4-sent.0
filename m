From: Bin Luo <luob87709@gmail.com>
To: perex@perex.cz, tiwai@suse.de
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] ALSA: serial-u16550: shut down buffer_timer on teardown
Date: Mon, 07 Dec 2026 15:54:43 +0800
Message-ID: <20261207075443.378-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796630083; l=3551;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=TAmuUvg7MJlTIGZlhFlcwWP3mXK2V0ST7pwNEOrN2yA=;
 b=R1AQ+uypOsfeGZowWvIrqSwGo+5Q5zz+QvgfCUBn4Nef0eq6ZdEgcLu3MJLqT6L2NtsWfzp40
 2RMYICaaOs4AELpgd5FvE6utbQeIAdSg16AyUnOpkhEAoVfWdLCbBUG
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In polling mode (uart->irq < 0), snd_uart16550_write_buffer() and
snd_uart16550_io_loop() arm uart->buffer_timer to periodically drain
buffered MIDI bytes into the UART FIFO. However, the driver never
synchronously shuts down uart->buffer_timer on teardown, and
snd_uart16550_buffer_timer() does not check whether the device has been
closed:

1. snd_uart16550_do_close() runs while holding uart->open_lock and only
   calls non-synchronous timer_delete(&uart->buffer_timer). If
   snd_uart16550_buffer_timer() is already executing on another CPU and
   waiting on uart->open_lock, it acquires the lock after do_close()
   returns, calls snd_uart16550_io_loop(uart) without checking
   uart->filemode == SERIAL_MODE_NOT_OPENED (unlike
   snd_uart16550_interrupt()), and can re-arm uart->buffer_timer if
   uart->buff_in_count > 0.

2. When the platform device is unbound or the module is unloaded,
   devres releases the UART I/O region and frees struct snd_uart16550
   without ever calling timer_shutdown_sync(&uart->buffer_timer),
   leaving a pending or running timer able to access freed memory and
   released I/O ports.

Guard snd_uart16550_buffer_timer() against SERIAL_MODE_NOT_OPENED under
uart->open_lock, and register a devm action right after timer_setup()
in snd_uart16550_create() to call timer_shutdown_sync(&uart->buffer_timer).
Because devres releases actions in LIFO order, snd_card_register()'s
trigger_card_free() closes all open substreams first, then the devm
action permanently shuts down buffer_timer before the IRQ, I/O port
region, and uart object are released (and likewise on probe failure).

Tested in QEMU KVM with KASAN, LOCKDEP, and DEBUG_OBJECTS_TIMERS
enabled against an emulated 16550A UART (port=0x2f8 irq=-1): 25 cycles
of module load, /dev/snd/midiC0D0 polling writes, close, and module
unload, plus 10 cycles of polling writes and sysfs driver unbind/bind,
all completing with zero KASAN, ODEBUG, or Lockdep warnings.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 sound/drivers/serial-u16550.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/sound/drivers/serial-u16550.c b/sound/drivers/serial-u16550.c
index 111111111111..222222222222 100644
--- a/sound/drivers/serial-u16550.c
+++ b/sound/drivers/serial-u16550.c
@@ -298,6 +298,8 @@ static void snd_uart16550_buffer_timer(struct timer_list *t)
 	uart = timer_container_of(uart, t, buffer_timer);
 	guard(spinlock_irqsave)(&uart->open_lock);
 	snd_uart16550_del_timer(uart);
+	if (uart->filemode == SERIAL_MODE_NOT_OPENED)
+		return;
 	snd_uart16550_io_loop(uart);
 }
 
@@ -733,6 +735,13 @@ static const struct snd_rawmidi_ops snd_uart16550_input =
 	.trigger =	snd_uart16550_input_trigger,
 };
 
+static void snd_uart16550_timer_shutdown(void *data)
+{
+	struct snd_uart16550 *uart = data;
+
+	timer_shutdown_sync(&uart->buffer_timer);
+}
+
 static int snd_uart16550_create(struct snd_card *card,
 				unsigned long iobase,
 				int irq,
@@ -780,6 +789,10 @@ static int snd_uart16550_create(struct snd_card *card,
 	memset(uart->prev_status, 0x80, sizeof(unsigned char) * SNDRV_SERIAL_MAX_OUTS);
 	timer_setup(&uart->buffer_timer, snd_uart16550_buffer_timer, 0);
 	uart->timer_running = 0;
+	err = devm_add_action_or_reset(card->dev,
+				       snd_uart16550_timer_shutdown, uart);
+	if (err < 0)
+		return err;
 
 	switch (uart->adaptor) {
 	case SNDRV_SERIAL_MS124W_SA:
-- 
2.43.0

