From: Bin Luo <luob87709@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v3] ALSA: serial-u16550: shut down buffer_timer on teardown
Date: Tue, 08 Dec 2026 12:46:28 +0800
Message-ID: <20261208044628.524-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796705188; l=7333;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=zTzTluAZNCEcVfIh9FMBtgRNGIW6mQTj/VlMtRtjqQM=;
 b=j4hjRFfx/FnKZEJI6PNRvvnqi6n7npVq7PYjYW5o7VhQjNjkiSlq8bU8kJg/Uffxs8pg60O1t
 A104G8/iPiCCFbPE+amDvO27yaHgaL06QGDItd5+0GJ7AqgB4dd8GVy
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In polling mode (uart->irq < 0), snd_uart16550_write_buffer() and
snd_uart16550_io_loop() arm uart->buffer_timer to periodically drain
buffered MIDI bytes into the UART FIFO.  However, the driver never
synchronously shuts down uart->buffer_timer on teardown, and
snd_uart16550_buffer_timer() does not check whether any substream is
still open:

1. snd_uart16550_do_close() runs while holding uart->open_lock and only
   calls non-synchronous timer_delete(&uart->buffer_timer).  If
   snd_uart16550_buffer_timer() is already executing on another CPU and
   waiting on uart->open_lock, it acquires the lock after do_close()
   returns, calls snd_uart16550_io_loop(uart) without checking the open
   bits in uart->filemode, and can re-arm uart->buffer_timer if
   uart->buff_in_count > 0.

2. If snd_rawmidi_output_trigger() races with
   snd_rawmidi_dev_disconnect(), SERIAL_MODE_OUTPUT_TRIGGERED (or
   SERIAL_MODE_INPUT_TRIGGERED) can remain set when
   snd_uart16550_output_close() (or snd_uart16550_input_close()) clears
   only the OPEN bit, skipping snd_uart16550_do_close() and leaving
   buffer_timer active while snd_card_free() frees uart->rmidi.

3. When the platform device is unbound or the module is unloaded (or if
   snd_card_register() fails after publishing the rawmidi device),
   devres releases the sound card, UART I/O region, and struct
   snd_uart16550 without ever calling
   timer_shutdown_sync(&uart->buffer_timer), leaving an active timer on
   freed memory:

     ODEBUG: free active (active state 0) object: ...
       object type: timer_list
       hint: snd_uart16550_buffer_timer+0x0/0xb0 [snd_serial_u16550]
     Call Trace:
      debug_check_no_obj_freed+0x4b7/0x600
      __free_pages_ok+0x5c1/0xdc0
      release_nodes+0xbe/0x120
      devres_release_all+0x105/0x170
      device_unbind_cleanup+0x76/0x260
      unbind_store+0xd6/0xf0

Fix this by:
- Checking SERIAL_MODE_INPUT_OPEN | SERIAL_MODE_OUTPUT_OPEN under
  uart->open_lock in snd_uart16550_buffer_timer() so a late timer
  callback returns immediately once all substreams have closed without
  touching uart->rmidi or re-arming the timer.
- Clearing uart->midi_input[substream->number] /
  uart->midi_output[substream->number] first in the close callbacks and
  clearing the direction's OPEN and TRIGGERED bits once no other
  substream in that direction remains open (avoiding both the
  disconnect race and premature teardown on multi-port adaptors).
- Registering a devm action right after timer_setup() in
  snd_uart16550_create() to call
  timer_shutdown_sync(&uart->buffer_timer).  In LIFO devres order,
  snd_card_register()'s trigger_card_free() closes all substreams and
  clears the OPEN bits first, then snd_uart16550_timer_shutdown()
  permanently shuts down buffer_timer before the IRQ, I/O port region,
  and uart object are freed (including on snd_card_register() failure).

Tested in QEMU KVM (v7.4-rc4, KASAN + LOCKDEP + DEBUG_OBJECTS_TIMERS)
against an emulated 16550A UART (port=0x2f8 irq=-1):
- Reproduced ODEBUG: free active on unpatched v7.4-rc4 during
  concurrent polling writes and sysfs unbind (with an mdelay(5) window
  before del_timer() in do_close()); 0 ODEBUG/KASAN with this patch
  under the same test.
- Verified clean across 25 module load/write/unload cycles, 10 sysfs
  unbind/bind cycles, and multi-substream concurrency (adaptor=4
  outs=2 closing substream 0 while substream 1 remains active), with
  0 KASAN, 0 ODEBUG, and 0 Lockdep warnings.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v3:
- Register devm_add_action_or_reset(snd_uart16550_timer_shutdown) right
  after timer_setup() in snd_uart16550_create() so snd_card_register()
  failure paths are also covered and trigger_card_free() runs first.
- Clear uart->midi_input[] / uart->midi_output[] first on close and
  only clear the direction's OPEN | TRIGGERED bits when no other
  substream in that direction remains open, fixing multi-port adaptors
  such as SNDRV_SERIAL_MS124W_MB and SNDRV_SERIAL_GENERIC.

Changes in v2:
- Clear TRIGGERED bits on close and check the OPEN bits directly in
  snd_uart16550_buffer_timer().

 sound/drivers/serial-u16550.c | 35 +++++++++++++++++++++++++++++++++--
 1 file changed, 33 insertions(+), 2 deletions(-)

diff --git a/sound/drivers/serial-u16550.c b/sound/drivers/serial-u16550.c
index 8f8bcbcdc879..8174d3a8b861 100644
--- a/sound/drivers/serial-u16550.c
+++ b/sound/drivers/serial-u16550.c
@@ -298,6 +298,8 @@ static void snd_uart16550_buffer_timer(struct timer_list *t)
 	uart = timer_container_of(uart, t, buffer_timer);
 	guard(spinlock_irqsave)(&uart->open_lock);
 	snd_uart16550_del_timer(uart);
+	if (!(uart->filemode & (SERIAL_MODE_INPUT_OPEN | SERIAL_MODE_OUTPUT_OPEN)))
+		return;
 	snd_uart16550_io_loop(uart);
 }
 
@@ -504,13 +506,28 @@ static int snd_uart16550_input_open(struct snd_rawmidi_substream *substream)
 	return 0;
 }
 
+static bool snd_uart16550_has_open_substream(struct snd_rawmidi_substream **subs,
+					     unsigned int count)
+{
+	unsigned int i;
+
+	for (i = 0; i < count; i++) {
+		if (subs[i])
+			return true;
+	}
+	return false;
+}
+
 static int snd_uart16550_input_close(struct snd_rawmidi_substream *substream)
 {
 	struct snd_uart16550 *uart = substream->rmidi->private_data;
 
 	guard(spinlock_irqsave)(&uart->open_lock);
-	uart->filemode &= ~SERIAL_MODE_INPUT_OPEN;
 	uart->midi_input[substream->number] = NULL;
+	if (!snd_uart16550_has_open_substream(uart->midi_input,
+					      ARRAY_SIZE(uart->midi_input)))
+		uart->filemode &= ~(SERIAL_MODE_INPUT_OPEN |
+				    SERIAL_MODE_INPUT_TRIGGERED);
 	if (uart->filemode == SERIAL_MODE_NOT_OPENED)
 		snd_uart16550_do_close(uart);
 	return 0;
@@ -545,8 +562,11 @@ static int snd_uart16550_output_close(struct snd_rawmidi_substream *substream)
 	struct snd_uart16550 *uart = substream->rmidi->private_data;
 
 	guard(spinlock_irqsave)(&uart->open_lock);
-	uart->filemode &= ~SERIAL_MODE_OUTPUT_OPEN;
 	uart->midi_output[substream->number] = NULL;
+	if (!snd_uart16550_has_open_substream(uart->midi_output,
+					      ARRAY_SIZE(uart->midi_output)))
+		uart->filemode &= ~(SERIAL_MODE_OUTPUT_OPEN |
+				    SERIAL_MODE_OUTPUT_TRIGGERED);
 	if (uart->filemode == SERIAL_MODE_NOT_OPENED)
 		snd_uart16550_do_close(uart);
 	return 0;
@@ -733,6 +753,13 @@ static const struct snd_rawmidi_ops snd_uart16550_input =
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
@@ -780,6 +807,10 @@ static int snd_uart16550_create(struct snd_card *card,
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


