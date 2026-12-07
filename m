From: Bin Luo <luob87709@gmail.com>
To: nkapron@google.com, gregkh@linuxfoundation.org
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] usb: gadget: f_uac1_legacy: fix playback_work and endpoint
 teardown races
Date: Mon, 07 Dec 2026 16:23:45 +0800
Message-ID: <20261207082345.513-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796631825; l=7911;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=fkFmfPjfz+wV9X8LP5Lr2a5SNgZW5CmWw2KRSiOle1U=;
 b=CJada/3J6ni8Latp5TGEwcPytMQRdrnEH4Ak8lxbirfhWaOiUkqQVQFlQyrbFE+BHJOK8ZJf9
 KPIvscNLT62ClqVAVoZXOChynVk+mLN7hElrm5iSr6/6MQAX4WRmvby
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

drivers/usb/gadget/function/f_uac1_legacy.c has several lifecycle and
locking bugs around playback_work, out_ep, and copy_buf:

1. f_audio_free() calls gaudio_cleanup(&audio->card) and kfree(audio)
   without ever cancelling audio->playback_work, and f_audio_unbind()
   never cancels playback_work or disables audio->out_ep either. If
   playback_work is pending or running on system_wq during unbind/free,
   f_audio_playback_work() accesses freed audio->lock / audio->play_queue
   and the already-closed ALSA card in u_audio_playback(). Any remaining
   f_audio_buf entries in play_queue or copy_buf are also leaked.

2. f_audio_disable() is an empty stub and never calls
   usb_ep_disable(audio->out_ep), leaving queued OUT requests active on
   disconnect or configuration reset. When requests do complete with a
   non-zero status (e.g. -ESHUTDOWN), f_audio_complete() never frees
   req->buf or the usb_request allocated in f_audio_set_alt().

3. In f_audio_set_alt() for alt == 0, copy_buf is added to
   audio->play_queue without holding audio->lock, without disabling
   out_ep, and without clearing audio->copy_buf = NULL. A second
   set_alt(alt=0) re-queues the same copy_buf onto play_queue (causing
   list corruption and double-free once f_audio_playback_work() frees
   it). Likewise, a repeated set_alt(alt=1) re-enables an already-active
   out_ep and overwrites audio->copy_buf.

4. f_audio_out_ep_complete() runs in USB completion context (with IRQs
   potentially disabled) but uses spin_lock_irq()/spin_unlock_irq()
   instead of spin_lock_irqsave()/spin_unlock_irqrestore(), and leaves
   audio->copy_buf pointing to the queued buffer if f_audio_buffer_alloc()
   subsequently fails.

Fix these issues by:
- Using spin_lock_irqsave()/spin_unlock_irqrestore() and clearing
  audio->copy_buf = NULL under audio->lock whenever copy_buf is moved
  onto play_queue.
- Disabling audio->out_ep in f_audio_disable(), f_audio_unbind(), and
  f_audio_set_alt(), and freeing OUT requests in f_audio_complete() on
  non-zero completion status.
- Cancelling audio->playback_work with cancel_work_sync() and draining
  any remaining play_queue/copy_buf buffers in f_audio_unbind() and
  f_audio_free() before gaudio_cleanup() and kfree(audio).

Tested in QEMU KVM with KASAN, LOCKDEP, and DEBUG_OBJECTS_WORK enabled
using usbip-vudc + vhci_hcd + snd-dummy + g_audio: 24 cycles across
three suites (repeated alt=1/alt=0/alt=0 transitions scheduling
playback_work, immediate disconnect and module unload with playback_work
pending, and disconnect/unload while out_ep is active with queued
requests), all passing with zero KASAN, ODEBUG, or Lockdep warnings.

Fixes: c6994e6f067c ("USB: gadget: add USB Audio Gadget driver")
Fixes: 8778eb0927dd ("usb: gadget: function: fix missing spinlock in f_uac1_legacy")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/usb/gadget/function/f_uac1_legacy.c | 78 ++++++++++++++++++---
 1 file changed, 69 insertions(+), 9 deletions(-)

diff --git a/drivers/usb/gadget/function/f_uac1_legacy.c b/drivers/usb/gadget/function/f_uac1_legacy.c
index 111111111111..222222222222 100644
--- a/drivers/usb/gadget/function/f_uac1_legacy.c
+++ b/drivers/usb/gadget/function/f_uac1_legacy.c
@@ -318,12 +318,34 @@ static void f_audio_playback_work(struct work_struct *data)
 	f_audio_buffer_free(play_buf);
 }
 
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
 	struct f_audio_buf *copy_buf = audio->copy_buf;
 	struct f_uac1_legacy_opts *opts;
+	unsigned long flags;
 	int audio_buf_size;
 	int err;
 
@@ -336,9 +358,10 @@ static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
 
 	/* Copy buffer is full, add it to the play_queue */
 	if (audio_buf_size - copy_buf->actual < req->actual) {
-		spin_lock_irq(&audio->lock);
+		spin_lock_irqsave(&audio->lock, flags);
 		list_add_tail(&copy_buf->list, &audio->play_queue);
-		spin_unlock_irq(&audio->lock);
+		audio->copy_buf = NULL;
+		spin_unlock_irqrestore(&audio->lock, flags);
 		schedule_work(&audio->playback_work);
 		copy_buf = f_audio_buffer_alloc(audio_buf_size);
 		if (IS_ERR(copy_buf))
@@ -404,6 +427,10 @@ static void f_audio_complete(struct usb_ep *ep, struct usb_request *req)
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
@@ -630,14 +657,24 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
 		return 0;
 	} else if (intf == audio->as_intf) {
 		if (alt == 1) {
+			if (audio->as_alt) {
+				usb_ep_disable(out_ep);
+				audio->as_alt = 0;
+			}
 			err = config_ep_by_speed(cdev->gadget, f, out_ep);
 			if (err)
 				return err;
 
-			usb_ep_enable(out_ep);
-			audio->copy_buf = f_audio_buffer_alloc(audio_buf_size);
-			if (IS_ERR(audio->copy_buf))
-				return -ENOMEM;
+			if (!audio->copy_buf) {
+				audio->copy_buf = f_audio_buffer_alloc(audio_buf_size);
+				if (IS_ERR(audio->copy_buf)) {
+					audio->copy_buf = NULL;
+					return -ENOMEM;
+				}
+			}
+			err = usb_ep_enable(out_ep);
+			if (err)
+				return err;
 
 			/*
 			 * allocate a bunch of read buffers
@@ -666,12 +703,20 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
 			}
 
 		} else {
-			struct f_audio_buf *copy_buf = audio->copy_buf;
-			if (copy_buf) {
+			struct f_audio_buf *copy_buf;
+			unsigned long flags;
+
+			if (audio->as_alt)
+				usb_ep_disable(out_ep);
+			spin_lock_irqsave(&audio->lock, flags);
+			copy_buf = audio->copy_buf;
+			audio->copy_buf = NULL;
+			if (copy_buf)
 				list_add_tail(&copy_buf->list,
-						&audio->play_queue);
+					      &audio->play_queue);
+			spin_unlock_irqrestore(&audio->lock, flags);
+			if (copy_buf)
 				schedule_work(&audio->playback_work);
-			}
 		}
 		audio->as_alt = alt;
 	}
@@ -697,7 +742,12 @@ static int f_audio_get_alt(struct usb_function *f, unsigned intf)
 
 static void f_audio_disable(struct usb_function *f)
 {
-	return;
+	struct f_audio *audio = func_to_audio(f);
+
+	if (audio->out_ep && audio->as_alt) {
+		usb_ep_disable(audio->out_ep);
+		audio->as_alt = 0;
+	}
 }
 
 /*-------------------------------------------------------------------------*/
@@ -943,6 +993,8 @@ static void f_audio_free(struct usb_function *f)
 	struct f_audio *audio = func_to_audio(f);
 	struct f_uac1_legacy_opts *opts;
 
+	cancel_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	gaudio_cleanup(&audio->card);
 	opts = container_of(f->fi, struct f_uac1_legacy_opts, func_inst);
 	kfree(audio);
@@ -953,6 +1005,14 @@ static void f_audio_free(struct usb_function *f)
 
 static void f_audio_unbind(struct usb_configuration *c, struct usb_function *f)
 {
+	struct f_audio *audio = func_to_audio(f);
+
+	if (audio->out_ep && audio->as_alt) {
+		usb_ep_disable(audio->out_ep);
+		audio->as_alt = 0;
+	}
+	cancel_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	usb_free_all_descriptors(f);
 }
 
-- 
2.43.0

