From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v4] usb: gadget: f_uac1_legacy: fix playback_work and
 endpoint teardown races
Date: Tue, 08 Dec 2026 15:40:22 +0800
Message-ID: <20261208074022.477-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796715622; l=19142;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=GR6QMhCMSTfKr5VrFJQ19DQXD21+b45MQwr1x2uRBxQ=;
 b=CR3Xr9it7/5ddoqIjIS1Ms4uzHPaO1/nf6eo82be6CjlBt+9y85aW0aMEgM3cwCas9jwa5nE1
 E3bRPsMt/hFBLLdo+iRiF9TNJ17TbXZyGdjp8EvDsWuTCp2RSdu5esM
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
   non-zero status (e.g. -ESHUTDOWN) or fail to queue, req->buf and req
   are leaked.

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
- Introducing a struct f_audio_req wrapper (recording the creation
  generation), a dedicated f_audio_out_complete() callback for OUT
  requests, and an out_reqs_live counter synchronized with
  wake_up_var()/wait_var_event().  Checking out_ep_enabled and
  out_ep_gen == areq->gen while holding audio->lock across
  usb_ep_queue() serializes OUT submission against
  f_audio_disable_out_ep() without needing post-queue usb_ep_dequeue(),
  prevents stale completions from adopting a newer generation, and
  avoids touching audio after out_reqs_live reaches zero.
- Setting out_ep_enabled = true and as_alt = 1 under audio->lock only
  after usb_ep_enable(out_ep) succeeds in f_audio_set_alt(alt == 1),
  protecting audio->as_alt reads in f_audio_get_alt() with audio->lock,
  breaking out of the setup loop if out_ep is disabled concurrently,
  and clearing audio->out_ep = NULL in f_audio_unbind() and the
  f_audio_bind() error path so f_audio_free() cannot dereference a
  dangling usb_ep pointer.
- Protecting all audio->copy_buf accesses and play_queue insertions
  with spin_lock_irqsave(&audio->lock, flags) while keeping
  f_audio_buffer_alloc() and schedule_work(&audio->playback_work)
  outside audio->lock, and re-queuing req on transient
  f_audio_buffer_alloc() failure so a single allocation failure does
  not drain the OUT request pool.
- Disabling out_ep in f_audio_disable(), f_audio_unbind(),
  f_audio_free(), and f_audio_set_alt(), waiting for out_reqs_live == 0,
  cancelling/disabling audio->playback_work, and draining remaining
  play_queue/copy_buf buffers before gaudio_cleanup() and kfree(audio).

Tested in QEMU KVM (v7.4-rc4, KASAN + LOCKDEP + DEBUG_OBJECTS_WORK)
using usbip-vudc + vhci_hcd + snd-dummy + g_audio:
- Unpatched v7.4-rc4 immediately triggers a KASAN slab-use-after-free
  on repeated alt=1/alt=0/alt=0 without any kernel modifications:

    BUG: KASAN: slab-use-after-free in f_audio_set_alt+0x7eb/0x800
    Write of size 8 at addr ffff888007989f50 by task swapper/0/0
    Call Trace:
     f_audio_set_alt+0x7eb/0x800
     composite_setup+0x1077/0x8680
    Allocated by task 0:
     f_audio_buffer_alloc+0x3e/0xc0
     f_audio_set_alt+0x3c2/0x800
    Freed by task 41:
     kfree+0x308/0x530
     process_one_work+0x8cf/0x19c0

- With this patch, 32 cycles across four suites (repeated
  alt=1/alt=0/alt=0, alt=0 + immediate unload, disconnect/unload while
  out_ep active, and live ISO OUT streaming + buffer rollover +
  disconnect/unload) all pass with 0 KASAN, 0 ODEBUG, and 0 Lockdep
  warnings.

Fixes: c6994e6f067c ("USB: gadget: add USB Audio Gadget driver")
Fixes: 8778eb0927dd ("usb: gadget: function: fix missing spinlock in f_uac1_legacy")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v4:
- Hold audio->lock across usb_ep_queue() after checking
  out_ep_enabled and out_ep_gen == areq->gen, removing post-queue
  usb_ep_dequeue() and the redundant lock/unlock on the steady-state
  ISO OUT completion path.
- Replace embedded wait_queue_head_t with wake_up_var()/wait_var_event()
  on out_reqs_live so f_audio_req_free() never touches audio after
  dropping the last live request count.
- Clear audio->out_ep = NULL in f_audio_unbind() (after draining live
  requests) and on the f_audio_bind() error path so f_audio_free()
  cannot dereference a dangling usb_ep pointer.
- Record creation generation in struct f_audio_req so stale completions
  cannot adopt a newer generation, break out of the f_audio_set_alt()
  request-queue loop on concurrent disable (only incrementing
  out_reqs_live under audio->lock while still enabled), and protect
  audio->as_alt under audio->lock in f_audio_disable_out_ep() and
  f_audio_get_alt().

Changes in v3:
- Track OUT requests via struct f_audio_req, dedicated
  f_audio_out_complete(), and out_reqs_live; set out_ep_enabled = true
  only after usb_ep_enable() succeeds; move f_audio_buffer_alloc() and
  schedule_work() outside audio->lock and re-queue on transient
  allocation failure.

Changes in v2:
- Protect audio->copy_buf under audio->lock, free OUT requests on
  non-requeued error paths, and use disable_work_sync() in
  f_audio_free().

 drivers/usb/gadget/function/f_uac1_legacy.c | 332 ++++++++++++++++----
 1 file changed, 279 insertions(+), 53 deletions(-)

diff --git a/drivers/usb/gadget/function/f_uac1_legacy.c b/drivers/usb/gadget/function/f_uac1_legacy.c
index 7c8d60c7e87d..66f072a44e71 100644
--- a/drivers/usb/gadget/function/f_uac1_legacy.c
+++ b/drivers/usb/gadget/function/f_uac1_legacy.c
@@ -11,6 +11,7 @@
 #include <linux/module.h>
 #include <linux/device.h>
 #include <linux/atomic.h>
+#include <linux/wait_bit.h>
 
 #include "u_uac1_legacy.h"
 
@@ -271,6 +272,15 @@ static void f_audio_buffer_free(struct f_audio_buf *audio_buf)
 }
 /*-------------------------------------------------------------------------*/
 
+struct f_audio;
+
+struct f_audio_req {
+	struct f_audio *audio;
+	struct usb_ep *ep;
+	struct usb_request *req;
+	unsigned int gen;
+};
+
 struct f_audio {
 	struct gaudio			card;
 
@@ -281,6 +291,9 @@ struct f_audio {
 	struct usb_ep			*out_ep;
 
 	spinlock_t			lock;
+	bool				out_ep_enabled;
+	unsigned int			out_ep_gen;
+	atomic_t			out_reqs_live;
 	struct f_audio_buf *copy_buf;
 	struct work_struct playback_work;
 	struct list_head play_queue;
@@ -318,12 +331,64 @@ static void f_audio_playback_work(struct work_struct *data)
 	f_audio_buffer_free(play_buf);
 }
 
-static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
+static void f_audio_req_free(struct f_audio_req *areq)
 {
-	struct f_audio *audio = req->context;
+	atomic_t *live = &areq->audio->out_reqs_live;
+
+	kfree(areq->req->buf);
+	usb_ep_free_request(areq->ep, areq->req);
+	kfree(areq);
+	if (atomic_dec_and_test(live))
+		wake_up_var(live);
+}
+
+static void f_audio_disable_out_ep(struct f_audio *audio)
+{
+	struct usb_ep *out_ep;
+	unsigned long flags;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep_enabled = false;
+	audio->as_alt = 0;
+	audio->out_ep_gen++;
+	out_ep = audio->out_ep;
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (out_ep)
+		usb_ep_disable(out_ep);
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
+static void f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
+{
+	struct f_audio_req *areq = req->context;
+	struct f_audio *audio = areq->audio;
 	struct usb_composite_dev *cdev = audio->card.func.config->cdev;
-	struct f_audio_buf *copy_buf = audio->copy_buf;
+	struct f_audio_buf *copy_buf;
+	struct f_audio_buf *new_buf = NULL;
 	struct f_uac1_legacy_opts *opts;
+	unsigned long flags;
+	bool schedule_playback = false;
 	int audio_buf_size;
 	int err;
 
@@ -331,42 +396,99 @@ static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
 			    func_inst);
 	audio_buf_size = opts->audio_buf_size;
 
-	if (!copy_buf)
-		return -EINVAL;
+	spin_lock_irqsave(&audio->lock, flags);
+	if (!audio->out_ep_enabled || audio->out_ep_gen != areq->gen) {
+		spin_unlock_irqrestore(&audio->lock, flags);
+		goto drop_req;
+	}
 
+	copy_buf = audio->copy_buf;
 	/* Copy buffer is full, add it to the play_queue */
-	if (audio_buf_size - copy_buf->actual < req->actual) {
-		spin_lock_irq(&audio->lock);
+	if (copy_buf && audio_buf_size - copy_buf->actual < req->actual) {
 		list_add_tail(&copy_buf->list, &audio->play_queue);
-		spin_unlock_irq(&audio->lock);
-		schedule_work(&audio->playback_work);
-		copy_buf = f_audio_buffer_alloc(audio_buf_size);
-		if (IS_ERR(copy_buf))
-			return -ENOMEM;
+		audio->copy_buf = NULL;
+		copy_buf = NULL;
+		schedule_playback = true;
 	}
 
-	memcpy(copy_buf->buf + copy_buf->actual, req->buf, req->actual);
-	copy_buf->actual += req->actual;
-	audio->copy_buf = copy_buf;
+	if (copy_buf) {
+		if (req->actual <= audio_buf_size - copy_buf->actual) {
+			memcpy(copy_buf->buf + copy_buf->actual, req->buf,
+			       req->actual);
+			copy_buf->actual += req->actual;
+		}
+		err = usb_ep_queue(ep, req, GFP_ATOMIC);
+		spin_unlock_irqrestore(&audio->lock, flags);
+		if (err) {
+			ERROR(cdev, "%s queue req: %d\n", ep->name, err);
+			goto drop_req;
+		}
+		return;
+	}
+
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (schedule_playback)
+		schedule_work(&audio->playback_work);
+
+	new_buf = f_audio_buffer_alloc(audio_buf_size);
+	if (IS_ERR(new_buf))
+		new_buf = NULL;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	if (!audio->out_ep_enabled || audio->out_ep_gen != areq->gen) {
+		spin_unlock_irqrestore(&audio->lock, flags);
+		if (new_buf)
+			f_audio_buffer_free(new_buf);
+		goto drop_req;
+	}
 
+	if (new_buf && !audio->copy_buf) {
+		audio->copy_buf = new_buf;
+		new_buf = NULL;
+	}
+	copy_buf = audio->copy_buf;
+	if (copy_buf && req->actual <= audio_buf_size - copy_buf->actual) {
+		memcpy(copy_buf->buf + copy_buf->actual, req->buf,
+		       req->actual);
+		copy_buf->actual += req->actual;
+	}
 	err = usb_ep_queue(ep, req, GFP_ATOMIC);
-	if (err)
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (new_buf)
+		f_audio_buffer_free(new_buf);
+	if (err) {
 		ERROR(cdev, "%s queue req: %d\n", ep->name, err);
+		goto drop_req;
+	}
+	return;
 
-	return 0;
+drop_req:
+	f_audio_req_free(areq);
+}
 
+static void f_audio_out_complete(struct usb_ep *ep, struct usb_request *req)
+{
+	struct f_audio_req *areq = req->context;
+
+	switch (req->status) {
+	case 0:
+		f_audio_out_ep_complete(ep, req);
+		break;
+	default:
+		f_audio_req_free(areq);
+		break;
+	}
 }
 
 static void f_audio_complete(struct usb_ep *ep, struct usb_request *req)
 {
 	struct f_audio *audio = req->context;
-	struct usb_ep *out_ep = audio->out_ep;
 
 	switch (req->status) {
 	case 0:
-		if (ep == out_ep) {
-			f_audio_out_ep_complete(ep, req);
-		} else if (audio->set_con) {
+		if (audio->set_con) {
 			struct usb_audio_control *con = audio->set_con;
 			u8 type = con->type;
 			u32 data;
@@ -629,51 +751,128 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
 		}
 		return 0;
 	} else if (intf == audio->as_intf) {
+		unsigned long flags;
+
 		if (alt == 1) {
+			struct f_audio_buf *copy_buf;
+			bool schedule_playback = false;
+			unsigned int gen;
+
+			spin_lock_irqsave(&audio->lock, flags);
+			out_ep = audio->out_ep;
+			spin_unlock_irqrestore(&audio->lock, flags);
+			if (!out_ep)
+				return -ENODEV;
+
+			f_audio_disable_out_ep(audio);
+
 			err = config_ep_by_speed(cdev->gadget, f, out_ep);
 			if (err)
 				return err;
 
-			usb_ep_enable(out_ep);
-			audio->copy_buf = f_audio_buffer_alloc(audio_buf_size);
-			if (IS_ERR(audio->copy_buf))
-				return -ENOMEM;
+			copy_buf = f_audio_buffer_alloc(audio_buf_size);
+			if (IS_ERR(copy_buf))
+				return PTR_ERR(copy_buf);
+
+			err = usb_ep_enable(out_ep);
+			if (err) {
+				f_audio_buffer_free(copy_buf);
+				return err;
+			}
+
+			spin_lock_irqsave(&audio->lock, flags);
+			if (!audio->out_ep) {
+				spin_unlock_irqrestore(&audio->lock, flags);
+				usb_ep_disable(out_ep);
+				f_audio_buffer_free(copy_buf);
+				return -ENODEV;
+			}
+			if (audio->copy_buf) {
+				list_add_tail(&audio->copy_buf->list,
+					      &audio->play_queue);
+				schedule_playback = true;
+			}
+			audio->copy_buf = copy_buf;
+			audio->out_ep_enabled = true;
+			audio->as_alt = 1;
+			gen = ++audio->out_ep_gen;
+			spin_unlock_irqrestore(&audio->lock, flags);
+
+			if (schedule_playback)
+				schedule_work(&audio->playback_work);
 
 			/*
 			 * allocate a bunch of read buffers
 			 * and queue them all at once.
 			 */
 			for (i = 0; i < req_count && err == 0; i++) {
+				struct f_audio_req *areq;
+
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
+					err = -ENOMEM;
+					break;
+				}
+				areq = kzalloc_obj(*areq, GFP_ATOMIC);
+				if (!areq) {
+					kfree(req->buf);
+					usb_ep_free_request(out_ep, req);
 					err = -ENOMEM;
+					break;
+				}
+				areq->audio = audio;
+				areq->ep = out_ep;
+				areq->req = req;
+				areq->gen = gen;
+				req->length = req_buf_size;
+				req->context = areq;
+				req->complete = f_audio_out_complete;
+
+				spin_lock_irqsave(&audio->lock, flags);
+				if (!audio->out_ep_enabled ||
+				    audio->out_ep_gen != gen) {
+					spin_unlock_irqrestore(&audio->lock,
+							       flags);
+					kfree(req->buf);
+					usb_ep_free_request(out_ep, req);
+					kfree(areq);
+					break;
+				}
+				atomic_inc(&audio->out_reqs_live);
+				err = usb_ep_queue(out_ep, req, GFP_ATOMIC);
+				spin_unlock_irqrestore(&audio->lock, flags);
+				if (err) {
+					ERROR(cdev, "%s queue req: %d\n",
+					      out_ep->name, err);
+					f_audio_req_free(areq);
+					break;
+				}
 			}
 
+			if (err)
+				f_audio_disable_out_ep(audio);
 		} else {
-			struct f_audio_buf *copy_buf = audio->copy_buf;
-			if (copy_buf) {
+			struct f_audio_buf *copy_buf;
+
+			f_audio_disable_out_ep(audio);
+
+			spin_lock_irqsave(&audio->lock, flags);
+			copy_buf = audio->copy_buf;
+			audio->copy_buf = NULL;
+			if (copy_buf)
 				list_add_tail(&copy_buf->list,
-						&audio->play_queue);
+					      &audio->play_queue);
+			spin_unlock_irqrestore(&audio->lock, flags);
+
+			if (copy_buf)
 				schedule_work(&audio->playback_work);
-			}
 		}
-		audio->as_alt = alt;
 	}
 
 	return err;
@@ -686,18 +885,27 @@ static int f_audio_get_alt(struct usb_function *f, unsigned intf)
 
 	if (intf == audio->ac_intf)
 		return audio->ac_alt;
-	else if (intf == audio->as_intf)
-		return audio->as_alt;
-	else
-		ERROR(cdev, "%s:%d Invalid Interface %d!\n",
-		      __func__, __LINE__, intf);
+	if (intf == audio->as_intf) {
+		unsigned long flags;
+		u8 alt;
+
+		spin_lock_irqsave(&audio->lock, flags);
+		alt = audio->as_alt;
+		spin_unlock_irqrestore(&audio->lock, flags);
+		return alt;
+	}
+
+	ERROR(cdev, "%s:%d Invalid Interface %d!\n",
+	      __func__, __LINE__, intf);
 
 	return -EINVAL;
 }
 
 static void f_audio_disable(struct usb_function *f)
 {
-	return;
+	struct f_audio *audio = func_to_audio(f);
+
+	f_audio_disable_out_ep(audio);
 }
 
 /*-------------------------------------------------------------------------*/
@@ -789,6 +997,7 @@ f_audio_bind(struct usb_configuration *c, struct usb_function *f)
 	return 0;
 
 fail:
+	audio->out_ep = NULL;
 	gaudio_cleanup(&audio->card);
 	return status;
 }
@@ -943,6 +1152,11 @@ static void f_audio_free(struct usb_function *f)
 	struct f_audio *audio = func_to_audio(f);
 	struct f_uac1_legacy_opts *opts;
 
+	f_audio_disable_out_ep(audio);
+	wait_var_event(&audio->out_reqs_live,
+		       atomic_read(&audio->out_reqs_live) == 0);
+	disable_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	gaudio_cleanup(&audio->card);
 	opts = container_of(f->fi, struct f_uac1_legacy_opts, func_inst);
 	kfree(audio);
@@ -953,6 +1167,17 @@ static void f_audio_free(struct usb_function *f)
 
 static void f_audio_unbind(struct usb_configuration *c, struct usb_function *f)
 {
+	struct f_audio *audio = func_to_audio(f);
+	unsigned long flags;
+
+	f_audio_disable_out_ep(audio);
+	wait_var_event(&audio->out_reqs_live,
+		       atomic_read(&audio->out_reqs_live) == 0);
+	cancel_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep = NULL;
+	spin_unlock_irqrestore(&audio->lock, flags);
 	usb_free_all_descriptors(f);
 }
 
@@ -974,6 +1199,7 @@ static struct usb_function *f_audio_alloc(struct usb_function_instance *fi)
 	mutex_unlock(&opts->lock);
 	INIT_LIST_HEAD(&audio->play_queue);
 	spin_lock_init(&audio->lock);
+	atomic_set(&audio->out_reqs_live, 0);
 
 	audio->card.func.bind = f_audio_bind;
 	audio->card.func.unbind = f_audio_unbind;
-- 
2.43.0


