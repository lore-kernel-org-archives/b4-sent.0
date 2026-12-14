From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v7] usb: gadget: f_uac1_legacy: fix playback_work and
 endpoint teardown races
Date: Mon, 14 Dec 2026 17:16:57 +0800
Message-ID: <20261214091657.491-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797239817; l=25198;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=AyZpn/X72DFufB339DPkkEaL7KazhssZj1yAs6Oojbg=;
 b=EYeDnT2r9//2oe0E5eUWjPU96/CXYr1pa6TJ8Ttymo+422NYSXDxjk4btOWWo6iC5tJOsvG1S
 XA/4jqV+hMJArn0LD1Q7kF2MUxhXJgVvRgtkPEH4GIB/3A7IaTs6YXX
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
  requests, an out_ep_users counter pinning out_ep/descriptors/audio
  against teardown, an out_ep_submitting counter with deferred
  out_ep_disable_pending handoff, and an out_reqs_live counter
  synchronized with wake_up_var()/wait_var_event().  This serializes
  unlocked usb_ep_queue() against usb_ep_disable() without holding
  audio->lock across usb_ep_queue() (avoiding recursive lock deadlocks
  on PIO UDCs that give back requests synchronously), prevents stale
  completions from adopting a newer generation, and avoids touching
  audio after out_ep_users or out_reqs_live reaches zero.
- Pinning out_ep via f_audio_out_ep_get()/f_audio_out_ep_put() across
  f_audio_set_alt() and f_audio_disable(), setting out_ep_enabled = true
  and as_alt = 1 under audio->lock only after usb_ep_enable(out_ep)
  succeeds, protecting audio->as_alt reads in f_audio_get_alt() with
  audio->lock, returning -ESHUTDOWN from the setup loop if out_ep is
  disabled concurrently, and clearing audio->out_ep = NULL atomically
  under audio->lock inside f_audio_teardown_out_ep() during unbind/free
  (and on the f_audio_bind() error path) before waiting for
  out_ep_users == 0, disabling out_ep, and waiting for
  out_reqs_live == 0.
- Protecting all audio->copy_buf accesses and play_queue insertions
  with spin_lock_irqsave(&audio->lock, flags) while keeping
  f_audio_buffer_alloc(), schedule_work(&audio->playback_work) (called
  before usb_ep_queue() while audio is still pinned), and
  usb_ep_queue() outside audio->lock, avoiding rollover on oversized
  packets or empty copy_buf, handling concurrent rollover after unlocked
  allocation, and backing off GFP_ATOMIC allocation retries for 100 ms
  on failure so a transient allocation failure neither drains the OUT
  request pool nor causes a per-packet retry storm.
- Disabling out_ep in f_audio_disable(), f_audio_unbind(),
  f_audio_free(), and f_audio_set_alt(), waiting for out_ep_users == 0
  and out_reqs_live == 0, cancelling/disabling audio->playback_work, and
  draining remaining play_queue/copy_buf buffers under audio->lock
  before gaudio_cleanup() and kfree(audio).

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
Changes in v7:
- Drop audio->lock before calling usb_ep_queue() in both
  f_audio_set_alt() and f_audio_out_ep_complete(), using an
  out_ep_submitting counter with deferred out_ep_disable_pending handoff
  so synchronous PIO UDCs (e.g. at91_udc, net2280) cannot recursively
  deadlock on audio->lock and unlocked usb_ep_queue() still cannot race
  with usb_ep_disable().
- Add an out_ep_users counter (f_audio_out_ep_get()/f_audio_out_ep_put())
  and remove the unlocked audio->out_ep read at the top of
  f_audio_set_alt(), so f_audio_teardown_out_ep() in unbind/free waits
  for concurrent f_audio_set_alt()/f_audio_disable()/usb_ep_queue()
  callers before disabling out_ep, freeing descriptors, and freeing
  audio.
- Call schedule_work(&audio->playback_work) before usb_ep_queue() in
  f_audio_out_ep_complete() so struct f_audio remains pinned by
  out_ep_users and out_reqs_live.
- Add a 100 ms alloc_retry_jiffies backoff after a GFP_ATOMIC
  f_audio_buffer_alloc() failure so sustained memory pressure does not
  cause a per-packet order-4 allocation retry storm.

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

Changes in v5:
- Rebase onto gregkh/usb.git usb-next (above commits ba4bbac98e65 and
  212960cede37) so the patch applies cleanly with zero fuzz; preserve
  the bound_here check on the f_audio_bind() error path.

Changes in v4:
- Hold audio->lock across the out_ep_enabled/out_ep_gen check and
  usb_ep_queue() so OUT submission is serialized with
  f_audio_disable_out_ep() without post-queue usb_ep_dequeue() or
  redundant lock acquisitions.
- Replace the out_ep_wq waitqueue with wake_up_var()/wait_var_event()
  on out_reqs_live so f_audio_req_free() never accesses audio after
  out_reqs_live drops to zero.
- Clear audio->out_ep = NULL in f_audio_unbind() and on the
  f_audio_bind() error path so f_audio_free() does not call
  usb_ep_disable() on a freed endpoint.
- Track per-request generation (areq->gen) so stale completions cannot
  adopt a newer alt=1 generation.
- Break out of the f_audio_set_alt(alt == 1) submission loop if out_ep
  is disabled concurrently, and protect audio->as_alt with audio->lock.

Changes in v3:
- Keep f_audio_buffer_alloc() and schedule_work() outside audio->lock,
  check out_ep_enabled under audio->lock before usb_ep_queue() (with
  usb_ep_dequeue() rollback on concurrent disable), and re-queue req on
  transient f_audio_buffer_alloc() failure instead of draining the pool.
- Only set out_ep_enabled = true after usb_ep_enable(out_ep) succeeds,
  and protect audio->as_alt reads in f_audio_get_alt().

Changes in v2:
- Add a struct f_audio_req wrapper and out_reqs_live counter so
  f_audio_unbind() and f_audio_free() wait for all in-flight OUT
  requests to complete before cancelling/disabling playback_work and
  freeing audio, without touching audio after the final request drops.
- Disable out_ep before re-enabling on repeated alt=1, check
  usb_ep_enable() errors, and free requests on allocation/queue failure.

 drivers/usb/gadget/function/f_uac1_legacy.c | 455 +++++++++++++++++---
 1 file changed, 390 insertions(+), 65 deletions(-)

diff --git a/drivers/usb/gadget/function/f_uac1_legacy.c b/drivers/usb/gadget/function/f_uac1_legacy.c
index a376d3c..9ce069b 100644
--- a/drivers/usb/gadget/function/f_uac1_legacy.c
+++ b/drivers/usb/gadget/function/f_uac1_legacy.c
@@ -11,6 +11,8 @@
 #include <linux/module.h>
 #include <linux/device.h>
 #include <linux/atomic.h>
+#include <linux/jiffies.h>
+#include <linux/wait_bit.h>
 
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
+	unsigned int gen;
+};
+
 struct f_audio {
 	struct gaudio			card;
 
@@ -281,6 +292,13 @@ struct f_audio {
 	struct usb_ep			*out_ep;
 
 	spinlock_t			lock;
+	bool				out_ep_enabled;
+	bool				out_ep_disable_pending;
+	unsigned int			out_ep_gen;
+	unsigned int			out_ep_submitting;
+	unsigned long			alloc_retry_jiffies;
+	atomic_t			out_ep_users;
+	atomic_t			out_reqs_live;
 	struct f_audio_buf *copy_buf;
 	struct work_struct playback_work;
 	struct list_head play_queue;
@@ -318,12 +336,132 @@ static void f_audio_playback_work(struct work_struct *data)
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
+static struct usb_ep *f_audio_out_ep_get(struct f_audio *audio)
+{
+	struct usb_ep *out_ep;
+	unsigned long flags;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	out_ep = audio->out_ep;
+	if (out_ep)
+		atomic_inc(&audio->out_ep_users);
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	return out_ep;
+}
+
+static void f_audio_out_ep_put(struct f_audio *audio)
+{
+	atomic_t *users = &audio->out_ep_users;
+
+	if (atomic_dec_and_test(users))
+		wake_up_var(users);
+}
+
+static void f_audio_disable_out_ep_atomic(struct f_audio *audio,
+					  struct usb_ep *out_ep)
+{
+	unsigned long flags;
+	bool do_disable;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep_enabled = false;
+	audio->as_alt = 0;
+	audio->out_ep_gen++;
+	if (audio->out_ep_submitting) {
+		audio->out_ep_disable_pending = true;
+		do_disable = false;
+	} else {
+		audio->out_ep_disable_pending = false;
+		do_disable = true;
+	}
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (do_disable)
+		usb_ep_disable(out_ep);
+}
+
+static void f_audio_finish_submit(struct f_audio *audio, struct usb_ep *ep)
+{
+	unsigned long flags;
+	bool do_disable = false;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep_submitting--;
+	if (!audio->out_ep_submitting && audio->out_ep_disable_pending) {
+		audio->out_ep_disable_pending = false;
+		do_disable = true;
+	}
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (do_disable)
+		usb_ep_disable(ep);
+}
+
+static void f_audio_teardown_out_ep(struct f_audio *audio)
+{
+	struct usb_ep *out_ep;
+	unsigned long flags;
+
+	spin_lock_irqsave(&audio->lock, flags);
+	audio->out_ep_enabled = false;
+	audio->out_ep_disable_pending = false;
+	audio->as_alt = 0;
+	audio->out_ep_gen++;
+	out_ep = audio->out_ep;
+	audio->out_ep = NULL;
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	wait_var_event(&audio->out_ep_users,
+		       atomic_read(&audio->out_ep_users) == 0);
+	if (out_ep)
+		usb_ep_disable(out_ep);
+	wait_var_event(&audio->out_reqs_live,
+		       atomic_read(&audio->out_reqs_live) == 0);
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
 
@@ -331,43 +469,121 @@ static int f_audio_out_ep_complete(struct usb_ep *ep, struct usb_request *req)
 			    func_inst);
 	audio_buf_size = opts->audio_buf_size;
 
-	if (!copy_buf)
-		return -EINVAL;
+	spin_lock_irqsave(&audio->lock, flags);
+	if (!audio->out_ep_enabled || audio->out_ep_gen != areq->gen) {
+		spin_unlock_irqrestore(&audio->lock, flags);
+		goto drop_req;
+	}
 
+	if (req->actual > audio_buf_size)
+		goto requeue_locked;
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
+		goto requeue_locked;
+	}
+
+	if (time_before(jiffies, audio->alloc_retry_jiffies))
+		goto requeue_locked;
+
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (schedule_playback) {
 		schedule_work(&audio->playback_work);
-		copy_buf = f_audio_buffer_alloc(audio_buf_size);
-		if (IS_ERR(copy_buf))
-			return -ENOMEM;
+		schedule_playback = false;
+	}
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
 	}
 
-	memcpy(copy_buf->buf + copy_buf->actual, req->buf, req->actual);
-	copy_buf->actual += req->actual;
-	audio->copy_buf = copy_buf;
+	if (!new_buf)
+		audio->alloc_retry_jiffies = jiffies + msecs_to_jiffies(100);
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
+
+requeue_locked:
+	audio->out_ep_submitting++;
+	atomic_inc(&audio->out_ep_users);
+	spin_unlock_irqrestore(&audio->lock, flags);
+
+	if (schedule_playback)
+		schedule_work(&audio->playback_work);
+	if (new_buf)
+		f_audio_buffer_free(new_buf);
 
 	err = usb_ep_queue(ep, req, GFP_ATOMIC);
-	if (err)
+	f_audio_finish_submit(audio, ep);
+	if (err) {
 		ERROR(cdev, "%s queue req: %d\n", ep->name, err);
+		f_audio_req_free(areq);
+	}
+	f_audio_out_ep_put(audio);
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
@@ -603,7 +819,7 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
 {
 	struct f_audio		*audio = func_to_audio(f);
 	struct usb_composite_dev *cdev = f->config->cdev;
-	struct usb_ep *out_ep = audio->out_ep;
+	struct usb_ep *out_ep;
 	struct usb_request *req;
 	struct f_uac1_legacy_opts *opts;
 	int req_buf_size, req_count, audio_buf_size;
@@ -630,54 +846,145 @@ static int f_audio_set_alt(struct usb_function *f, unsigned intf, unsigned alt)
 		}
 		return 0;
 	} else if (intf == audio->as_intf) {
+		unsigned long flags;
+
+		out_ep = f_audio_out_ep_get(audio);
+		if (!out_ep)
+			return -ENODEV;
+
 		if (alt == 1) {
+			struct f_audio_buf *copy_buf;
+			bool schedule_playback = false;
+			unsigned int gen;
+
+			f_audio_disable_out_ep_atomic(audio, out_ep);
+
+			spin_lock_irqsave(&audio->lock, flags);
+			if (!audio->out_ep || audio->out_ep_submitting) {
+				err = !audio->out_ep ? -ENODEV : -EBUSY;
+				spin_unlock_irqrestore(&audio->lock, flags);
+				goto out_put_ep;
+			}
+			spin_unlock_irqrestore(&audio->lock, flags);
+
 			err = config_ep_by_speed(cdev->gadget, f, out_ep);
 			if (err)
-				return err;
+				goto out_put_ep;
 
-			usb_ep_enable(out_ep);
-			audio->copy_buf = f_audio_buffer_alloc(audio_buf_size);
-			if (IS_ERR(audio->copy_buf)) {
-				audio->copy_buf = NULL;
-				return -ENOMEM;
+			copy_buf = f_audio_buffer_alloc(audio_buf_size);
+			if (IS_ERR(copy_buf)) {
+				err = PTR_ERR(copy_buf);
+				goto out_put_ep;
 			}
 
+			err = usb_ep_enable(out_ep);
+			if (err) {
+				f_audio_buffer_free(copy_buf);
+				goto out_put_ep;
+			}
+
+			spin_lock_irqsave(&audio->lock, flags);
+			if (!audio->out_ep || audio->out_ep_submitting) {
+				err = !audio->out_ep ? -ENODEV : -EBUSY;
+				spin_unlock_irqrestore(&audio->lock, flags);
+				usb_ep_disable(out_ep);
+				f_audio_buffer_free(copy_buf);
+				goto out_put_ep;
+			}
+			if (audio->copy_buf) {
+				list_add_tail(&audio->copy_buf->list,
+					      &audio->play_queue);
+				schedule_playback = true;
+			}
+			audio->copy_buf = copy_buf;
+			audio->out_ep_enabled = true;
+			audio->out_ep_disable_pending = false;
+			audio->alloc_retry_jiffies = jiffies;
+			audio->as_alt = 1;
+			gen = ++audio->out_ep_gen;
+			spin_unlock_irqrestore(&audio->lock, flags);
+
+			if (schedule_playback)
+				schedule_work(&audio->playback_work);
+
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
 					err = -ENOMEM;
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
+					err = -ENOMEM;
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
+				audio->out_ep_submitting++;
+				atomic_inc(&audio->out_reqs_live);
+				spin_unlock_irqrestore(&audio->lock, flags);
+
+				err = usb_ep_queue(out_ep, req, GFP_ATOMIC);
+				f_audio_finish_submit(audio, out_ep);
+				if (err) {
+					ERROR(cdev, "%s queue req: %d\n",
+					      out_ep->name, err);
+					f_audio_req_free(areq);
+					break;
+				}
 			}
 
+			if (err)
+				f_audio_disable_out_ep_atomic(audio, out_ep);
 		} else {
-			struct f_audio_buf *copy_buf = audio->copy_buf;
-			if (copy_buf) {
+			struct f_audio_buf *copy_buf;
+
+			f_audio_disable_out_ep_atomic(audio, out_ep);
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
+out_put_ep:
+		f_audio_out_ep_put(audio);
 	}
 
 	return err;
@@ -690,18 +997,33 @@ static int f_audio_get_alt(struct usb_function *f, unsigned intf)
 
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
+	struct usb_ep *out_ep;
+
+	out_ep = f_audio_out_ep_get(audio);
+	if (!out_ep)
+		return;
+
+	f_audio_disable_out_ep_atomic(audio, out_ep);
+	f_audio_out_ep_put(audio);
 }
 
 /*-------------------------------------------------------------------------*/
@@ -795,6 +1117,7 @@ f_audio_bind(struct usb_configuration *c, struct usb_function *f)
 	return 0;
 
 fail:
+	audio->out_ep = NULL;
 	/* Only tear down the ALSA devices if this bind opened them; the */
 	if (bound_here) {
 		gaudio_cleanup(&audio->card);
@@ -952,16 +1275,10 @@ static void f_audio_free(struct usb_function *f)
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
 
+	f_audio_teardown_out_ep(audio);
+	disable_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	gaudio_cleanup(&audio->card);
 	opts = container_of(f->fi, struct f_uac1_legacy_opts, func_inst);
 	kfree(audio);
@@ -972,6 +1289,11 @@ static void f_audio_free(struct usb_function *f)
 
 static void f_audio_unbind(struct usb_configuration *c, struct usb_function *f)
 {
+	struct f_audio *audio = func_to_audio(f);
+
+	f_audio_teardown_out_ep(audio);
+	cancel_work_sync(&audio->playback_work);
+	f_audio_free_playback_buffers(audio);
 	usb_free_all_descriptors(f);
 }
 
@@ -993,6 +1315,9 @@ static struct usb_function *f_audio_alloc(struct usb_function_instance *fi)
 	mutex_unlock(&opts->lock);
 	INIT_LIST_HEAD(&audio->play_queue);
 	spin_lock_init(&audio->lock);
+	audio->alloc_retry_jiffies = jiffies;
+	atomic_set(&audio->out_ep_users, 0);
+	atomic_set(&audio->out_reqs_live, 0);
 
 	audio->card.func.bind = f_audio_bind;
 	audio->card.func.unbind = f_audio_unbind;
-- 
2.43.0


