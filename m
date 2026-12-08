From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v3] usb: gadget: f_uac1_legacy: fix playback_work and
 endpoint teardown races
Date: Tue, 08 Dec 2026 12:46:31 +0800
Message-ID: <20261208044631.532-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796705191; l=17169;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=BGCb1g5565Zj4zfPho85h5M+1ZIl4dBHWJoYvXGu5Ac=;
 b=B/IG7ZTOWcEyMdZmDqt0T78oWsRxl2lN/qU4XaXuTdyLw6QB5WU3A9gJIDOIZe67tCtBRZ8fE
 9GnDdHiu1l5BAvuvCEd1zLdCn/DJPOnTVjCeZdq/DdACdCyAPFIuDFl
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
- Introducing a refcounted struct f_audio_req wrapper, a dedicated
  f_audio_out_complete() callback for OUT requests, and an
  out_reqs_live counter + out_ep_wq wait queue.  Holding a temporary
  reference across usb_ep_queue() lets a racing submission safely call
  usb_ep_dequeue() if f_audio_disable_out_ep() cleared out_ep_enabled
  concurrently, and waiting for out_reqs_live == 0 in f_audio_unbind()
  and f_audio_free() guarantees all OUT requests and completion
  callbacks have finished before playback_work is stopped and audio is
  freed.
- Setting out_ep_enabled = true only after usb_ep_enable(out_ep)
  succeeds in f_audio_set_alt(alt == 1).
- Protecting all audio->copy_buf accesses and play_queue insertions
  with spin_lock_irqsave(&audio->lock, flags) while moving
  f_audio_buffer_alloc() and schedule_work(&audio->playback_work)
  outside audio->lock, and re-queuing req on transient
  f_audio_buffer_alloc() failure so a single allocation failure does
  not drain the OUT request pool.
- Disabling out_ep in f_audio_disable(), f_audio_unbind(),
  f_audio_free(), and f_audio_set_alt(), cancelling/disabling
  audio->playback_work, and draining remaining play_queue/copy_buf
  buffers before gaudio_cleanup() and kfree(audio).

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
Changes in v3:
- Track OUT requests via refcounted struct f_audio_req, dedicated
  f_audio_out_complete(), and out_reqs_live / out_ep_wq; hold a ref
  across usb_ep_queue() and call usb_ep_dequeue() if out_ep_enabled
  became false concurrently, then wait for out_reqs_live == 0 in
  f_audio_unbind() and f_audio_free() so no request can be stranded
  past audio free.
- Set out_ep_enabled = true only after usb_ep_enable(out_ep) succeeds
  in f_audio_set_alt(alt == 1).
- Move f_audio_buffer_alloc() and schedule_work(&audio->playback_work)
  outside audio->lock, and re-queue req on transient
  f_audio_buffer_alloc() failure instead of draining the request pool.

Changes in v2:
- Protect audio->copy_buf under audio->lock, free OUT requests on
  non-requeued error paths, and use disable_work_sync() in
  f_audio_free().

 drivers/usb/gadget/function/f_uac1_legacy.c | 301 ++++++++++++++++----
 1 file changed, 251 insertions(+), 50 deletions(-)

diff --git a/drivers/usb/gadget/function/f_uac1_legacy.c b/drivers/usb/gadget/function/f_uac1_legacy.c
index 7c8d60c7e87d..f4be7c860494 100644
--- a/drivers/usb/gadget/function/f_uac1_legacy.c
+++ b/drivers/usb/gadget/function/f_uac1_legacy.c
@@ -11,6 +11,8 @@
 #include <linux/module.h>
 #include <linux/device.h>
 #include <linux/atomic.h>
+#include <linux/refcount.h>
+#include <linux/wait.h>
 
 #include "u_uac1_legacy.h"
 
@@ -271,6 +273,15 @@ static void f_audio_buffer_free(struct f_audio_buf *audio_buf)
 }
 /*-------------------------------------------------------------------------*/
 
+struct f_audio;
+
+struct f_audio_req {
+	struct f_audio *audio;
+	struct usb_ep *ep;
+	struct usb_request *req;
+	refcount_t ref;
+};
+
 struct f_audio {
 	struct gaudio			card;
 
@@ -281,6 +292,10 @@ struct f_audio {
 	struct usb_ep			*out_ep;
 
 	spinlock_t			lock;
+	bool				out_ep_enabled;
+	unsigned int			out_ep_gen;
+	atomic_t			out_reqs_live;
+	wait_queue_head_t		out_ep_wq;
 	struct f_audio_buf *copy_buf;
 	struct work_struct playback_work;
 	struct list_head play_queue;
@@ -318,12 +333,67 @@ static void f_audio_playback_work(struct work_struct *data)
 	f_audio_buffer_free(play_buf);
 }
 
-static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
+static void f_audio_req_put(struct f_audio_req *areq)
 {
-	struct f_audio *audio = req->context;
+	struct f_audio *audio;
+
+	if (!refcount_dec_and_test(&areq->ref))
+		return;
+
+	audio = areq->audio;
+	kfree(areq->req->buf);
+	usb_ep_free_request(areq->ep, areq->req);
+	kfree(areq);
+	if (atomic_dec_and_test(&audio->out_reqs_live))
+		wake_up(&audio->out_ep_wq);
+}
+
+static void f_audio_disable_out_ep(struct f_audio *audio)
+{
+	unsigned long flags;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep_enabled = false;
+	audio->out_ep_gen++;
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (audio->out_ep)
+		usb_ep_disable(audio->out_ep);
+	audio->as_alt = 0;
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
+	struct f_audio_buf *copy_buf, *new_buf = NULL;
 	struct f_uac1_legacy_opts *opts;
+	unsigned long flags;
+	bool sched_work = false;
+	bool enabled;
+	unsigned int gen;
 	int audio_buf_size;
 	int err;
 
@@ -331,42 +401,104 @@ static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
 			    func_inst);
 	audio_buf_size = opts->audio_buf_size;
 
-	if (!copy_buf)
-		return -EINVAL;
-
-	/* Copy buffer is full, add it to the play_queue */
-	if (audio_buf_size - copy_buf->actual < req->actual) {
-		spin_lock_irq(&audio->lock);
-		list_add_tail(&copy_buf->list, &audio->play_queue);
-		spin_unlock_irq(&audio->lock);
-		schedule_work(&audio->playback_work);
-		copy_buf = f_audio_buffer_alloc(audio_buf_size);
-		if (IS_ERR(copy_buf))
-			return -ENOMEM;
+	spin_lock_irqsave(&audio->lock, flags);
+	if (!audio->out_ep_enabled) {
+		spin_unlock_irqrestore(&audio->lock, flags);
+		goto drop_req;
 	}
+	gen = audio->out_ep_gen;
+
+	copy_buf = audio->copy_buf;
+	/* Copy buffer is missing or full: flush and allocate outside lock */
+	if (!copy_buf || audio_buf_size - copy_buf->actual < req->actual) {
+		if (copy_buf) {
+			list_add_tail(&copy_buf->list, &audio->play_queue);
+			audio->copy_buf = NULL;
+			sched_work = true;
+		}
+		spin_unlock_irqrestore(&audio->lock, flags);
 
-	memcpy(copy_buf->buf + copy_buf->actual, req->buf, req->actual);
-	copy_buf->actual += req->actual;
-	audio->copy_buf = copy_buf;
+		if (sched_work)
+			schedule_work(&audio->playback_work);
 
+		new_buf = f_audio_buffer_alloc(audio_buf_size);
+		if (IS_ERR(new_buf)) {
+			new_buf = NULL;
+			goto requeue;
+		}
+
+		spin_lock_irqsave(&audio->lock, flags);
+		if (!audio->out_ep_enabled || audio->out_ep_gen != gen) {
+			spin_unlock_irqrestore(&audio->lock, flags);
+			f_audio_buffer_free(new_buf);
+			goto drop_req;
+		}
+		if (!audio->copy_buf) {
+			audio->copy_buf = new_buf;
+			new_buf = NULL;
+		}
+		copy_buf = audio->copy_buf;
+	}
+
+	if (req->actual <= audio_buf_size - copy_buf->actual) {
+		memcpy(copy_buf->buf + copy_buf->actual, req->buf, req->actual);
+		copy_buf->actual += req->actual;
+	}
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (new_buf)
+		f_audio_buffer_free(new_buf);
+
+requeue:
+	spin_lock_irqsave(&audio->lock, flags);
+	enabled = audio->out_ep_enabled && audio->out_ep_gen == gen;
+	spin_unlock_irqrestore(&audio->lock, flags);
+	if (!enabled)
+		goto drop_req;
+
+	/*
+	 * Keep an extra reference across usb_ep_queue() so that if
+	 * f_audio_disable_out_ep() races with submission we can safely
+	 * dequeue the request without req being freed underneath us.
+	 */
+	refcount_inc(&areq->ref);
 	err = usb_ep_queue(ep, req, GFP_ATOMIC);
-	if (err)
+	if (err) {
 		ERROR(cdev, "%s queue req: %d\n", ep->name, err);
+		f_audio_req_put(areq);
+		goto drop_req;
+	}
 
-	return 0;
+	spin_lock_irqsave(&audio->lock, flags);
+	enabled = audio->out_ep_enabled && audio->out_ep_gen == gen;
+	spin_unlock_irqrestore(&audio->lock, flags);
+	if (!enabled)
+		usb_ep_dequeue(ep, req);
+
+	f_audio_req_put(areq);
+	return;
+
+drop_req:
+	f_audio_req_put(areq);
+}
+
+static void f_audio_out_complete(struct usb_ep *ep, struct usb_request *req)
+{
+	struct f_audio_req *areq = req->context;
 
+	if (req->status == 0)
+		f_audio_out_ep_complete(ep, req);
+	else
+		f_audio_req_put(areq);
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
@@ -630,50 +762,106 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
 		return 0;
 	} else if (intf == audio->as_intf) {
 		if (alt == 1) {
+			struct f_audio_buf *new_buf;
+			unsigned long flags;
+			unsigned int gen;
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
+			spin_unlock_irqrestore(&audio->lock, flags);
+			if (new_buf)
+				f_audio_buffer_free(new_buf);
+
+			err = usb_ep_enable(out_ep);
+			if (err)
+				return err;
+
+			spin_lock_irqsave(&audio->lock, flags);
+			audio->out_ep_gen++;
+			audio->out_ep_enabled = true;
+			gen = audio->out_ep_gen;
+			audio->as_alt = 1;
+			spin_unlock_irqrestore(&audio->lock, flags);
+
 			/*
 			 * allocate a bunch of read buffers
 			 * and queue them all at once.
 			 */
 			for (i = 0; i < req_count && err == 0; i++) {
+				struct f_audio_req *areq;
+				bool enabled;
+
+				areq = kzalloc_obj(*areq, GFP_ATOMIC);
+				if (!areq) {
+					err = -ENOMEM;
+					break;
+				}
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
+					kfree(areq);
 					err = -ENOMEM;
+					break;
+				}
+				req->buf = kzalloc(req_buf_size, GFP_ATOMIC);
+				if (!req->buf) {
+					usb_ep_free_request(out_ep, req);
+					kfree(areq);
+					err = -ENOMEM;
+					break;
+				}
+				areq->audio = audio;
+				areq->ep = out_ep;
+				areq->req = req;
+				refcount_set(&areq->ref, 2);
+				atomic_inc(&audio->out_reqs_live);
+
+				req->length = req_buf_size;
+				req->context = areq;
+				req->complete = f_audio_out_complete;
+				err = usb_ep_queue(out_ep, req, GFP_ATOMIC);
+				if (err) {
+					ERROR(cdev, "%s queue req: %d\n",
+					      out_ep->name, err);
+					f_audio_req_put(areq);
+					f_audio_req_put(areq);
+					break;
+				}
+				spin_lock_irqsave(&audio->lock, flags);
+				enabled = audio->out_ep_enabled &&
+					  audio->out_ep_gen == gen;
+				spin_unlock_irqrestore(&audio->lock, flags);
+				if (!enabled)
+					usb_ep_dequeue(out_ep, req);
+				f_audio_req_put(areq);
 			}
 
 		} else {
-			struct f_audio_buf *copy_buf = audio->copy_buf;
-			if (copy_buf) {
+			struct f_audio_buf *copy_buf;
+			unsigned long flags;
+
+			f_audio_disable_out_ep(audio);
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
-		audio->as_alt = alt;
 	}
 
 	return err;
@@ -697,7 +885,9 @@ static int f_audio_get_alt(struct usb_function *f, unsigned intf)
 
 static void f_audio_disable(struct usb_function *f)
 {
-	return;
+	struct f_audio *audio = func_to_audio(f);
+
+	f_audio_disable_out_ep(audio);
 }
 
 /*-------------------------------------------------------------------------*/
@@ -943,6 +1133,10 @@ static void f_audio_free(struct usb_function *f)
 	struct f_audio *audio = func_to_audio(f);
 	struct f_uac1_legacy_opts *opts;
 
+	f_audio_disable_out_ep(audio);
+	wait_event(audio->out_ep_wq, atomic_read(&audio->out_reqs_live) == 0);
+	disable_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	gaudio_cleanup(&audio->card);
 	opts = container_of(f->fi, struct f_uac1_legacy_opts, func_inst);
 	kfree(audio);
@@ -953,6 +1147,12 @@ static void f_audio_free(struct usb_function *f)
 
 static void f_audio_unbind(struct usb_configuration *c, struct usb_function *f)
 {
+	struct f_audio *audio = func_to_audio(f);
+
+	f_audio_disable_out_ep(audio);
+	wait_event(audio->out_ep_wq, atomic_read(&audio->out_reqs_live) == 0);
+	cancel_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	usb_free_all_descriptors(f);
 }
 
@@ -974,6 +1174,7 @@ static struct usb_function *f_audio_alloc(struct usb_function_instance *fi)
 	mutex_unlock(&opts->lock);
 	INIT_LIST_HEAD(&audio->play_queue);
 	spin_lock_init(&audio->lock);
+	init_waitqueue_head(&audio->out_ep_wq);
 
 	audio->card.func.bind = f_audio_bind;
 	audio->card.func.unbind = f_audio_unbind;
-- 
2.43.0


