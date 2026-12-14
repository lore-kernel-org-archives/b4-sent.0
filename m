From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v6] usb: gadget: f_uac1_legacy: fix playback_work and
 endpoint teardown races
Date: Mon, 14 Dec 2026 16:18:22 +0800
Message-ID: <20261214081822.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797236302; l=20999;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=82EmkpPfDXJItvlP7Jshdbh2Iv6O6VaI8WOSbusjv2o=;
 b=RjNOedp5W1jNLcJ98sdjFt5dg9uhgQMd7ZGol5Nu+WNCy0hpq/SMsTmJc6tlZQySXN4i32YCx
 lvOEL1EKcKFClPQ2AbAvYYwZy3cWV4UeULHaFafU6XO5U4Vz7AnP6Cm
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Even after commit 212960cede37 ("usb: gadget: f_uac1_legacy: fix copy_buf
lifetime on queue handoff and free"),
drivers/usb/gadget/function/f_uac1_legacy.c still has several lifecycle,
locking, and request-leak bugs around playback_work, out_ep, and copy_buf:

1. f_audio_disable() is an empty stub and f_audio_unbind() only frees
   descriptors without disabling audio->out_ep, draining in-flight OUT
   requests, or cancelling audio->playback_work.  In f_audio_free(),
   cancel_work_sync(&audio->playback_work) and the unlocked play_queue /
   copy_buf cleanup run without first disabling out_ep or waiting for
   active OUT completions, allowing an in-flight OUT completion to race
   on audio->copy_buf or re-schedule playback_work after
   cancel_work_sync() and access the freed f_audio / closed ALSA card.

2. Queued OUT requests completing with a non-zero status (e.g.
   -ESHUTDOWN) or failing usb_ep_queue() / f_audio_buffer_alloc() leak
   req->buf and req (and f_audio_set_alt(alt == 1) ignores
   usb_ep_enable() errors and leaks requests on failure).

3. In f_audio_set_alt() for alt == 0, audio->copy_buf and
   audio->play_queue are accessed without holding audio->lock and
   without disabling out_ep.  Likewise, f_audio_out_ep_complete() reads,
   copies into, and updates audio->copy_buf outside audio->lock, racing
   with concurrent f_audio_set_alt() / f_audio_unbind() / f_audio_free()
   on another CPU.

4. f_audio_out_ep_complete() runs in USB completion context (with IRQs
   potentially disabled) but uses spin_lock_irq()/spin_unlock_irq()
   instead of spin_lock_irqsave()/spin_unlock_irqrestore().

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
  returning -ESHUTDOWN from the setup loop if out_ep is disabled
  concurrently, and clearing audio->out_ep = NULL atomically under
  audio->lock inside f_audio_disable_out_ep() during unbind/free (and
  on the f_audio_bind() error path) before usb_ep_disable() and
  wait_var_event(), preventing concurrent f_audio_set_alt() from
  re-enabling out_ep during teardown or leaving f_audio_free() with a
  dangling usb_ep pointer.
- Protecting all audio->copy_buf accesses and play_queue insertions
  with spin_lock_irqsave(&audio->lock, flags) while keeping
  f_audio_buffer_alloc() and schedule_work(&audio->playback_work)
  outside audio->lock, avoiding rollover on oversized packets or empty
  copy_buf, handling concurrent rollover after unlocked allocation, and
  re-queuing req on transient f_audio_buffer_alloc() failure so a single
  allocation failure does not drain the OUT request pool.
- Disabling out_ep in f_audio_disable(), f_audio_unbind(),
  f_audio_free(), and f_audio_set_alt(), waiting for out_reqs_live == 0,
  cancelling/disabling audio->playback_work, and draining remaining
  play_queue/copy_buf buffers under audio->lock before gaudio_cleanup()
  and kfree(audio).

Tested in QEMU KVM (v7.4-rc4, KASAN + LOCKDEP + DEBUG_OBJECTS_WORK)
using usbip-vudc + vhci_hcd + snd-dummy + g_audio across 32 cycles in
four suites (repeated alt=1/alt=0/alt=0, alt=0 + immediate unload,
disconnect/unload while out_ep active, and live ISO OUT streaming +
buffer rollover + disconnect/unload), all passing with 0 KASAN,
0 ODEBUG, and 0 Lockdep warnings.

Fixes: c6994e6f067c ("USB: gadget: add USB Audio Gadget driver")
Fixes: 8778eb0927dd ("usb: gadget: function: fix missing spinlock in f_uac1_legacy")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v6:
- Clear audio->out_ep = NULL atomically under audio->lock inside
  f_audio_disable_out_ep(audio, true) before usb_ep_disable() and
  wait_var_event() in f_audio_unbind()/f_audio_free(), preventing a
  concurrent f_audio_set_alt(alt == 1) on UDCs without async callbacks
  from re-enabling out_ep after unbind waits and hanging f_audio_free().
- In f_audio_out_ep_complete(), skip rollover when req->actual exceeds
  audio_buf_size or copy_buf->actual == 0, and roll over a concurrently
  filled audio->copy_buf when re-acquiring audio->lock after
  f_audio_buffer_alloc() instead of dropping the packet.
- Return -ESHUTDOWN from f_audio_set_alt(alt == 1) when out_ep is
  concurrently disabled during the request submission loop.
  (Note: audio->lock is intentionally kept across usb_ep_queue() to
  serialize OUT submission against f_audio_disable_out_ep() without
  re-introducing post-queue dequeue races.)

Changes in v5:
- Rebase onto gregkh/usb.git usb-next (above commits ba4bbac98e65 and
  212960cede37) so the patch applies cleanly with zero fuzz; preserve
  the bound_here guard in f_audio_bind() and update the commit
  description to reflect the remaining races on top of 212960cede37.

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
 drivers/usb/gadget/function/f_uac1_legacy.c | 360 ++++++++++++++++----
 1 file changed, 297 insertions(+), 63 deletions(-)

diff --git a/drivers/usb/gadget/function/f_uac1_legacy.c b/drivers/usb/gadget/function/f_uac1_legacy.c
index a376d3c5e949..5ad6fbddca71 100644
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
@@ -318,12 +331,66 @@ static void f_audio_playback_work(struct work_struct *data)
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
+static void f_audio_disable_out_ep(struct f_audio *audio, bool clear_ep)
+{
+	struct usb_ep *out_ep;
+	unsigned long flags;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep_enabled = false;
+	audio->as_alt = 0;
+	audio->out_ep_gen++;
+	out_ep = audio->out_ep;
+	if (clear_ep)
+		audio->out_ep = NULL;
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
 
@@ -331,43 +398,121 @@ static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
 			    func_inst);
 	audio_buf_size = opts->audio_buf_size;
 
-	if (!copy_buf)
-		return -EINVAL;
+	spin_lock_irqsave(&audio->lock, flags);
+	if (!audio->out_ep_enabled || audio->out_ep_gen != areq->gen) {
+		spin_unlock_irqrestore(&audio->lock, flags);
+		goto drop_req;
+	}
 
+	if (req->actual > audio_buf_size) {
+		err = usb_ep_queue(ep, req, GFP_ATOMIC);
+		spin_unlock_irqrestore(&audio->lock, flags);
+		if (err) {
+			ERROR(cdev, "%s queue req: %d\n", ep->name, err);
+			goto drop_req;
+		}
+		return;
+	}
+
+	copy_buf = audio->copy_buf;
 	/* Copy buffer is full, add it to the play_queue */
-	if (audio_buf_size - copy_buf->actual < req->actual) {
-		spin_lock_irq(&audio->lock);
+	if (copy_buf && copy_buf->actual &&
+	    audio_buf_size - copy_buf->actual < req->actual) {
 		list_add_tail(&copy_buf->list, &audio->play_queue);
 		audio->copy_buf = NULL;
-		spin_unlock_irq(&audio->lock);
+		copy_buf = NULL;
+		schedule_playback = true;
+	}
+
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
+	if (schedule_playback) {
 		schedule_work(&audio->playback_work);
-		copy_buf = f_audio_buffer_alloc(audio_buf_size);
-		if (IS_ERR(copy_buf))
-			return -ENOMEM;
+		schedule_playback = false;
 	}
 
-	memcpy(copy_buf->buf + copy_buf->actual, req->buf, req->actual);
-	copy_buf->actual += req->actual;
-	audio->copy_buf = copy_buf;
+	new_buf = f_audio_buffer_alloc(audio_buf_size);
+	if (IS_ERR(new_buf))
+		new_buf = NULL;
 
+	spin_lock_irqsave(&audio->lock, flags);
+	if (!audio->out_ep_enabled || audio->out_ep_gen != areq->gen) {
+		spin_unlock_irqrestore(&audio->lock, flags);
+		if (new_buf)
+			f_audio_buffer_free(new_buf);
+		goto drop_req;
+	}
+
+	copy_buf = audio->copy_buf;
+	if (copy_buf && copy_buf->actual &&
+	    audio_buf_size - copy_buf->actual < req->actual && new_buf) {
+		list_add_tail(&copy_buf->list, &audio->play_queue);
+		audio->copy_buf = new_buf;
+		new_buf = NULL;
+		schedule_playback = true;
+	} else if (new_buf && !copy_buf) {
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
+	if (schedule_playback)
+		schedule_work(&audio->playback_work);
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
@@ -630,54 +775,129 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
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
+			f_audio_disable_out_ep(audio, false);
+
 			err = config_ep_by_speed(cdev->gadget, f, out_ep);
 			if (err)
 				return err;
 
-			usb_ep_enable(out_ep);
-			audio->copy_buf = f_audio_buffer_alloc(audio_buf_size);
-			if (IS_ERR(audio->copy_buf)) {
-				audio->copy_buf = NULL;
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
 			}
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
+					err = -ESHUTDOWN;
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
+				f_audio_disable_out_ep(audio, false);
 		} else {
-			struct f_audio_buf *copy_buf = audio->copy_buf;
-			if (copy_buf) {
+			struct f_audio_buf *copy_buf;
+
+			f_audio_disable_out_ep(audio, false);
+
+			spin_lock_irqsave(&audio->lock, flags);
+			copy_buf = audio->copy_buf;
+			audio->copy_buf = NULL;
+			if (copy_buf)
 				list_add_tail(&copy_buf->list,
-						&audio->play_queue);
-				audio->copy_buf = NULL;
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
@@ -690,18 +910,27 @@ static int f_audio_get_alt(struct usb_function *f, unsigned intf)
 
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
+	f_audio_disable_out_ep(audio, false);
 }
 
 /*-------------------------------------------------------------------------*/
@@ -795,6 +1024,7 @@ f_audio_bind(struct usb_configuration *c, struct usb_function *f)
 	return 0;
 
 fail:
+	audio->out_ep = NULL;
 	/* Only tear down the ALSA devices if this bind opened them; the */
 	if (bound_here) {
 		gaudio_cleanup(&audio->card);
@@ -952,16 +1182,12 @@ static void f_audio_free(struct usb_function *f)
 {
 	struct f_audio *audio = func_to_audio(f);
 	struct f_uac1_legacy_opts *opts;
-	struct f_audio_buf *buf, *tmp;
-
-	cancel_work_sync(&audio->playback_work);
-	list_for_each_entry_safe(buf, tmp, &audio->play_queue, list) {
-		list_del(&buf->list);
-		f_audio_buffer_free(buf);
-	}
-	if (audio->copy_buf)
-		f_audio_buffer_free(audio->copy_buf);
 
+	f_audio_disable_out_ep(audio, true);
+	wait_var_event(&audio->out_reqs_live,
+		       atomic_read(&audio->out_reqs_live) == 0);
+	disable_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	gaudio_cleanup(&audio->card);
 	opts = container_of(f->fi, struct f_uac1_legacy_opts, func_inst);
 	kfree(audio);
@@ -972,6 +1198,13 @@ static void f_audio_free(struct usb_function *f)
 
 static void f_audio_unbind(struct usb_configuration *c, struct usb_function *f)
 {
+	struct f_audio *audio = func_to_audio(f);
+
+	f_audio_disable_out_ep(audio, true);
+	wait_var_event(&audio->out_reqs_live,
+		       atomic_read(&audio->out_reqs_live) == 0);
+	cancel_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	usb_free_all_descriptors(f);
 }
 
@@ -993,6 +1226,7 @@ static struct usb_function *f_audio_alloc(struct usb_function_instance *fi)
 	mutex_unlock(&opts->lock);
 	INIT_LIST_HEAD(&audio->play_queue);
 	spin_lock_init(&audio->lock);
+	atomic_set(&audio->out_reqs_live, 0);
 
 	audio->card.func.bind = f_audio_bind;
 	audio->card.func.unbind = f_audio_unbind;
-- 
2.43.0


