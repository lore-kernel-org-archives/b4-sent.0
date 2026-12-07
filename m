From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2] usb: gadget: f_uac1_legacy: fix playback_work and
 endpoint teardown races
Date: Mon, 07 Dec 2026 20:35:17 +0800
Message-ID: <20261207123517.514-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796646917; l=11807;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=wdZIJh/ru0sh7P6IGpt81W8BVbfCbg06G1Q9+TlFdHs=;
 b=6jJknREvh4UwZjkL+IK5j5ZUGtGeZA7vX6NrruS/y+CpryKw+X1NUVccWQmjFrCgZ6OIHT5nj
 TS26Z2Yr19CB7CW0yRo2WV7RkkH40cW/mQldFHw2gW/6aMfJJ3C1ZSn
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

drivers/usb/gadget/function/f_uac1_legacy.c has several lifecycle,
locking, and request-leak bugs around playback_work, out_ep, and
copy_buf:

1. f_audio_free() calls gaudio_cleanup(&audio->card) and kfree(audio)
   without cancelling or disabling audio->playback_work, and
   f_audio_unbind() never disables audio->out_ep or cancels
   playback_work either.  If playback_work is pending or running on
   system_wq during unbind/free, f_audio_playback_work() accesses freed
   audio->lock / audio->play_queue and the already-closed ALSA card in
   u_audio_playback().  Remaining f_audio_buf entries in play_queue or
   copy_buf are also leaked.

2. f_audio_disable() is an empty stub and never calls
   usb_ep_disable(audio->out_ep), leaving queued OUT requests active on
   disconnect or configuration reset.  When requests complete with a
   non-zero status (e.g. -ESHUTDOWN) or fail inside
   f_audio_out_ep_complete() (!copy_buf, allocation failure, or
   usb_ep_queue() error), req->buf and req are leaked.

3. In f_audio_set_alt() for alt == 0, copy_buf is added to
   audio->play_queue without holding audio->lock, without disabling
   out_ep, and without clearing audio->copy_buf = NULL.  A second
   set_alt(alt=0) re-queues the same copy_buf onto play_queue (causing
   list corruption and double-free once f_audio_playback_work() frees
   it).  Likewise, f_audio_out_ep_complete() reads, copies into, and
   updates audio->copy_buf outside audio->lock, racing with concurrent
   usb_ep_disable() / f_audio_set_alt() / f_audio_unbind() on another
   CPU.

4. f_audio_out_ep_complete() runs in USB completion context (with IRQs
   potentially disabled) but uses spin_lock_irq()/spin_unlock_irq()
   instead of spin_lock_irqsave()/spin_unlock_irqrestore(), and leaves
   audio->copy_buf pointing to the queued buffer if
   f_audio_buffer_alloc() subsequently fails.

Fix these issues by:
- Protecting all audio->copy_buf accesses, out_ep_enabled state,
  play_queue insertions, and playback_work scheduling under
  spin_lock_irqsave(&audio->lock, flags) in f_audio_out_ep_complete(),
  f_audio_set_alt(), and f_audio_disable_out_ep(), allocating new
  buffers into a local variable before publishing under audio->lock.
- Freeing req->buf and req on all non-requeued error paths in
  f_audio_out_ep_complete(), f_audio_complete(), and f_audio_set_alt().
- Disabling audio->out_ep and clearing out_ep_enabled in
  f_audio_disable(), f_audio_unbind(), and f_audio_set_alt(), and
  cancelling/disabling audio->playback_work and draining remaining
  play_queue/copy_buf buffers in f_audio_unbind() and f_audio_free()
  before gaudio_cleanup() and kfree(audio).

Tested in QEMU KVM (v7.4-rc4, KASAN + LOCKDEP + DEBUG_OBJECTS_WORK)
using usbip-vudc + vhci_hcd + snd-dummy + g_audio: 24 cycles across
three suites (repeated alt=1/alt=0/alt=0 transitions scheduling
playback_work, immediate disconnect and module unload with playback_work
pending, and disconnect/unload while out_ep is active with queued
requests), all passing with 0 KASAN, 0 ODEBUG, and 0 Lockdep warnings.

Fixes: c6994e6f067c ("USB: gadget: add USB Audio Gadget driver")
Fixes: 8778eb0927dd ("usb: gadget: function: fix missing spinlock in f_uac1_legacy")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Protect all audio->copy_buf reads/writes, out_ep_enabled state, and
  schedule_work(&audio->playback_work) calls under audio->lock so a
  concurrent f_audio_out_ep_complete() on another CPU cannot UAF
  copy_buf, double-queue it, or re-schedule playback_work after
  disable/unbind.
- Allocate copy_buf into a local variable before assigning under
  audio->lock in f_audio_set_alt(alt == 1) so ERR_PTR(-ENOMEM) is
  never published to audio->copy_buf.
- Free req->buf and req on all non-requeued error paths in
  f_audio_out_ep_complete() and f_audio_set_alt().
- Use disable_work_sync(&audio->playback_work) in f_audio_free().

 drivers/usb/gadget/function/f_uac1_legacy.c | 167 ++++++++++++++++----
 1 file changed, 132 insertions(+), 35 deletions(-)

diff --git a/drivers/usb/gadget/function/f_uac1_legacy.c b/drivers/usb/gadget/function/f_uac1_legacy.c
index 7c8d60c7e87d..9b833b86f0ed 100644
--- a/drivers/usb/gadget/function/f_uac1_legacy.c
+++ b/drivers/usb/gadget/function/f_uac1_legacy.c
@@ -281,6 +281,7 @@ struct f_audio {
 	struct usb_ep			*out_ep;
 
 	spinlock_t			lock;
+	bool				out_ep_enabled;
 	struct f_audio_buf *copy_buf;
 	struct work_struct playback_work;
 	struct list_head play_queue;
@@ -318,43 +319,96 @@ static void f_audio_playback_work(struct work_struct *data)
 	f_audio_buffer_free(play_buf);
 }
 
+static void f_audio_disable_out_ep(struct f_audio *audio)
+{
+	unsigned long flags;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep_enabled = false;
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (audio->out_ep && audio->as_alt) {
+		usb_ep_disable(audio->out_ep);
+		audio->as_alt = 0;
+	}
+}
+
+static void f_audio_free_playback_buffers(struct f_audio *audio)
+{
+	struct f_audio_buf *play_buf, *tmp;
+	struct f_audio_buf *copy_buf;
+	unsigned long flags;
+	LIST_HEAD(to_free);
+
+	spin_lock_irqsave(&audio->lock, flags);
+	list_splice_init(&audio->play_queue, &to_free);
+	copy_buf = audio->copy_buf;
+	audio->copy_buf = NULL;
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	list_for_each_entry_safe(play_buf, tmp, &to_free, list) {
+		list_del(&play_buf->list);
+		f_audio_buffer_free(play_buf);
+	}
+	if (copy_buf)
+		f_audio_buffer_free(copy_buf);
+}
+
 static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
 {
 	struct f_audio *audio = req->context;
 	struct usb_composite_dev *cdev = audio->card.func.config->cdev;
-	struct f_audio_buf *copy_buf = audio->copy_buf;
+	struct f_audio_buf *copy_buf;
 	struct f_uac1_legacy_opts *opts;
+	unsigned long flags;
 	int audio_buf_size;
-	int err;
+	int err = 0;
 
 	opts = container_of(audio->card.func.fi, struct f_uac1_legacy_opts,
 			    func_inst);
 	audio_buf_size = opts->audio_buf_size;
 
-	if (!copy_buf)
-		return -EINVAL;
+	spin_lock_irqsave(&audio->lock, flags);
+	if (!audio->out_ep_enabled || !audio->copy_buf) {
+		spin_unlock_irqrestore(&audio->lock, flags);
+		err = -EINVAL;
+		goto free_req;
+	}
+
+	copy_buf = audio->copy_buf;
 
 	/* Copy buffer is full, add it to the play_queue */
 	if (audio_buf_size - copy_buf->actual < req->actual) {
-		spin_lock_irq(&audio->lock);
 		list_add_tail(&copy_buf->list, &audio->play_queue);
-		spin_unlock_irq(&audio->lock);
+		audio->copy_buf = NULL;
 		schedule_work(&audio->playback_work);
 		copy_buf = f_audio_buffer_alloc(audio_buf_size);
-		if (IS_ERR(copy_buf))
-			return -ENOMEM;
+		if (IS_ERR(copy_buf)) {
+			spin_unlock_irqrestore(&audio->lock, flags);
+			err = PTR_ERR(copy_buf);
+			goto free_req;
+		}
+		audio->copy_buf = copy_buf;
 	}
 
-	memcpy(copy_buf->buf + copy_buf->actual, req->buf, req->actual);
-	copy_buf->actual += req->actual;
-	audio->copy_buf = copy_buf;
+	if (req->actual <= audio_buf_size - copy_buf->actual) {
+		memcpy(copy_buf->buf + copy_buf->actual, req->buf, req->actual);
+		copy_buf->actual += req->actual;
+	}
+	spin_unlock_irqrestore(&audio->lock, flags);
 
 	err = usb_ep_queue(ep, req, GFP_ATOMIC);
-	if (err)
+	if (err) {
 		ERROR(cdev, "%s queue req: %d\n", ep->name, err);
+		goto free_req;
+	}
 
 	return 0;
 
+free_req:
+	kfree(req->buf);
+	usb_ep_free_request(ep, req);
+	return err;
 }
 
 static void f_audio_complete(struct usb_ep *ep, struct usb_request *req)
@@ -404,6 +458,10 @@ static void f_audio_complete(struct usb_ep *ep, struct usb_request *req)
 		}
 		break;
 	default:
+		if (ep == out_ep) {
+			kfree(req->buf);
+			usb_ep_free_request(ep, req);
+		}
 		break;
 	}
 }
@@ -630,48 +688,78 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
 		return 0;
 	} else if (intf == audio->as_intf) {
 		if (alt == 1) {
+			struct f_audio_buf *new_buf;
+			unsigned long flags;
+
+			f_audio_disable_out_ep(audio);
 			err = config_ep_by_speed(cdev->gadget, f, out_ep);
 			if (err)
 				return err;
 
-			usb_ep_enable(out_ep);
-			audio->copy_buf = f_audio_buffer_alloc(audio_buf_size);
-			if (IS_ERR(audio->copy_buf))
+			new_buf = f_audio_buffer_alloc(audio_buf_size);
+			if (IS_ERR(new_buf))
 				return -ENOMEM;
 
+			spin_lock_irqsave(&audio->lock, flags);
+			if (!audio->copy_buf) {
+				audio->copy_buf = new_buf;
+				new_buf = NULL;
+			}
+			audio->out_ep_enabled = true;
+			spin_unlock_irqrestore(&audio->lock, flags);
+			if (new_buf)
+				f_audio_buffer_free(new_buf);
+
+			err = usb_ep_enable(out_ep);
+			if (err) {
+				spin_lock_irqsave(&audio->lock, flags);
+				audio->out_ep_enabled = false;
+				spin_unlock_irqrestore(&audio->lock, flags);
+				return err;
+			}
+
 			/*
 			 * allocate a bunch of read buffers
 			 * and queue them all at once.
 			 */
 			for (i = 0; i < req_count && err == 0; i++) {
 				req = usb_ep_alloc_request(out_ep, GFP_ATOMIC);
-				if (req) {
-					req->buf = kzalloc(req_buf_size,
-							GFP_ATOMIC);
-					if (req->buf) {
-						req->length = req_buf_size;
-						req->context = audio;
-						req->complete =
-							f_audio_complete;
-						err = usb_ep_queue(out_ep,
-							req, GFP_ATOMIC);
-						if (err)
-							ERROR(cdev,
-							"%s queue req: %d\n",
-							out_ep->name, err);
-					} else
-						err = -ENOMEM;
-				} else
+				if (!req) {
+					err = -ENOMEM;
+					break;
+				}
+				req->buf = kzalloc(req_buf_size, GFP_ATOMIC);
+				if (!req->buf) {
+					usb_ep_free_request(out_ep, req);
 					err = -ENOMEM;
+					break;
+				}
+				req->length = req_buf_size;
+				req->context = audio;
+				req->complete = f_audio_complete;
+				err = usb_ep_queue(out_ep, req, GFP_ATOMIC);
+				if (err) {
+					ERROR(cdev, "%s queue req: %d\n",
+					      out_ep->name, err);
+					kfree(req->buf);
+					usb_ep_free_request(out_ep, req);
+				}
 			}
 
 		} else {
-			struct f_audio_buf *copy_buf = audio->copy_buf;
+			struct f_audio_buf *copy_buf;
+			unsigned long flags;
+
+			f_audio_disable_out_ep(audio);
+			spin_lock_irqsave(&audio->lock, flags);
+			copy_buf = audio->copy_buf;
+			audio->copy_buf = NULL;
 			if (copy_buf) {
 				list_add_tail(&copy_buf->list,
-						&audio->play_queue);
+					      &audio->play_queue);
 				schedule_work(&audio->playback_work);
 			}
+			spin_unlock_irqrestore(&audio->lock, flags);
 		}
 		audio->as_alt = alt;
 	}
@@ -697,7 +785,9 @@ static int f_audio_get_alt(struct usb_function *f, unsigned intf)
 
 static void f_audio_disable(struct usb_function *f)
 {
-	return;
+	struct f_audio *audio = func_to_audio(f);
+
+	f_audio_disable_out_ep(audio);
 }
 
 /*-------------------------------------------------------------------------*/
@@ -943,6 +1033,8 @@ static void f_audio_free(struct usb_function *f)
 	struct f_audio *audio = func_to_audio(f);
 	struct f_uac1_legacy_opts *opts;
 
+	disable_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	gaudio_cleanup(&audio->card);
 	opts = container_of(f->fi, struct f_uac1_legacy_opts, func_inst);
 	kfree(audio);
@@ -953,6 +1045,11 @@ static void f_audio_free(struct usb_function *f)
 
 static void f_audio_unbind(struct usb_configuration *c, struct usb_function *f)
 {
+	struct f_audio *audio = func_to_audio(f);
+
+	f_audio_disable_out_ep(audio);
+	cancel_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	usb_free_all_descriptors(f);
 }
 
-- 
2.43.0


