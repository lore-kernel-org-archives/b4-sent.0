From: Bin Luo <luob87709@gmail.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] Input: uinput - serialize FF request lookup and completion
 with requests_lock
Date: Wed, 16 Dec 2026 11:10:45 +0800
Message-ID: <20261216031045.497-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797390645; l=6414;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=0pasexCsVWxCIOpGQZPAptXOUYPgnouSyEPMqN01+VQ=;
 b=MSnwMInQ2kPTueu6k/3zrU+QxX7Vd9HKZeviBIHuzct8ngt0h4BpOpHFzzs75zcYjfDAXDz62
 JC7v9latT+UAiPv53rtQEpyycyWl7Gf+gsg2k7e398p2SrS2bJ9kwaE
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

uinput_dev_upload_effect() and uinput_dev_erase_effect() allocate
struct uinput_request on the kernel stack and publish a pointer to it in
udev->requests[id] via uinput_request_reserve_slot().  When the request
completes (or times out or fails to send), uinput_request_submit() calls
uinput_request_release_slot() under udev->requests_lock and returns,
destroying the stack frame of struct uinput_request.

However, uinput_ioctl_handler() handles UI_BEGIN_FF_UPLOAD,
UI_END_FF_UPLOAD, UI_BEGIN_FF_ERASE, and UI_END_FF_ERASE under
udev->mutex without holding udev->requests_lock, calling
uinput_request_find() locklessly and dereferencing req (including
calling complete(&req->done) and copying *req->u.upload.effect/old to
userspace) without preventing uinput_request_submit() from releasing the
slot and unwinding its stack frame.

If userspace invokes UI_BEGIN_FF_UPLOAD/ERASE or a second
UI_END_FF_UPLOAD/ERASE on the same request_id concurrently with
uinput_request_submit() waking up and returning (or timing out),
uinput_ioctl_handler() reads and writes the already-unwound stack frame
of the submitting thread.  On v7.4-rc4 with KASAN and DEBUG_SPINLOCK,
this immediately triggers a stack use-after-free write and RCU stall:

  BUG: spinlock bad magic on CPU#0, uinput_ff_selft/90
   lock: 0xffff88800cedfc40, .magic: ffff8880
   do_raw_spin_lock+0x1f4/0x270
   complete+0x1b/0x1b0
   uinput_ioctl_handler.isra.0+0x452/0x1740
  rcu: INFO: rcu_preempt detected stalls on CPUs/tasks:
  BUG: KASAN: out-of-bounds in do_raw_spin_lock+0x229/0x270
  Write of size 4 at addr ffff88800cedfc48 by task uinput_ff_selft/90

Hold udev->requests_lock around uinput_request_find() and all accesses
to req in UI_BEGIN_FF_UPLOAD, UI_BEGIN_FF_ERASE, UI_END_FF_UPLOAD, and
UI_END_FF_ERASE (copying effect data into the local struct before
unlocking and calling copy_to_user()), assert requests_lock in
uinput_request_find(), and track a completed flag on struct
uinput_request under requests_lock so a request cannot be completed
twice or accessed after completion.  Because uinput_request_submit()
cannot return until uinput_request_release_slot() acquires
udev->requests_lock, req is guaranteed to remain valid throughout the
critical section.

Fixes: ff462551235d ("Input: uinput - switch to the new FF interface")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/input/misc/uinput.c | 30 +++++++++++++++++++++++++-----
 1 file changed, 25 insertions(+), 5 deletions(-)

diff --git a/drivers/input/misc/uinput.c b/drivers/input/misc/uinput.c
index d32fa4b..1adeab1 100644
--- a/drivers/input/misc/uinput.c
+++ b/drivers/input/misc/uinput.c
@@ -44,6 +44,7 @@ struct uinput_request {
 	unsigned int		code;	/* UI_FF_UPLOAD, UI_FF_ERASE */
 
 	int			retval;
+	bool			completed;
 	struct completion	done;
 
 	union {
@@ -122,6 +123,8 @@ static bool uinput_request_alloc_id(struct uinput_device *udev,
 static struct uinput_request *uinput_request_find(struct uinput_device *udev,
 						  unsigned int id)
 {
+	lockdep_assert_held(&udev->requests_lock);
+
 	/* Find an input request, by ID. Returns NULL if the ID isn't valid. */
 	if (id >= UINPUT_NUM_REQUESTS)
 		return NULL;
@@ -185,6 +188,7 @@ static int uinput_request_submit(struct uinput_device *udev,
 	 * complete it at any time, so it must be initialized first.
 	 */
 	init_completion(&request->done);
+	request->completed = false;
 
 	retval = uinput_request_reserve_slot(udev, request);
 	if (retval)
@@ -219,8 +223,9 @@ static void uinput_flush_requests(struct uinput_device *udev)
 
 	for (i = 0; i < UINPUT_NUM_REQUESTS; i++) {
 		request = udev->requests[i];
-		if (request) {
+		if (request && !request->completed) {
 			request->retval = -ENODEV;
+			request->completed = true;
 			complete(&request->done);
 		}
 	}
@@ -1011,9 +1016,11 @@ static long uinput_ioctl_handler(struct file *file, unsigned int cmd,
 		if (retval)
 			goto out;
 
+		spin_lock(&udev->requests_lock);
 		req = uinput_request_find(udev, ff_up.request_id);
 		if (!req || req->code != UI_FF_UPLOAD ||
-		    !req->u.upload.effect) {
+		    !req->u.upload.effect || req->completed) {
+			spin_unlock(&udev->requests_lock);
 			retval = -EINVAL;
 			goto out;
 		}
@@ -1024,6 +1031,7 @@ static long uinput_ioctl_handler(struct file *file, unsigned int cmd,
 			ff_up.old = *req->u.upload.old;
 		else
 			memset(&ff_up.old, 0, sizeof(struct ff_effect));
+		spin_unlock(&udev->requests_lock);
 
 		retval = uinput_ff_upload_to_user(p, &ff_up);
 		goto out;
@@ -1034,14 +1042,18 @@ static long uinput_ioctl_handler(struct file *file, unsigned int cmd,
 			goto out;
 		}
 
+		spin_lock(&udev->requests_lock);
 		req = uinput_request_find(udev, ff_erase.request_id);
-		if (!req || req->code != UI_FF_ERASE) {
+		if (!req || req->code != UI_FF_ERASE || req->completed) {
+			spin_unlock(&udev->requests_lock);
 			retval = -EINVAL;
 			goto out;
 		}
 
 		ff_erase.retval = 0;
 		ff_erase.effect_id = req->u.effect_id;
+		spin_unlock(&udev->requests_lock);
+
 		if (copy_to_user(p, &ff_erase, sizeof(ff_erase))) {
 			retval = -EFAULT;
 			goto out;
@@ -1054,15 +1066,19 @@ static long uinput_ioctl_handler(struct file *file, unsigned int cmd,
 		if (retval)
 			goto out;
 
+		spin_lock(&udev->requests_lock);
 		req = uinput_request_find(udev, ff_up.request_id);
 		if (!req || req->code != UI_FF_UPLOAD ||
-		    !req->u.upload.effect) {
+		    !req->u.upload.effect || req->completed) {
+			spin_unlock(&udev->requests_lock);
 			retval = -EINVAL;
 			goto out;
 		}
 
 		req->retval = ff_up.retval;
+		req->completed = true;
 		complete(&req->done);
+		spin_unlock(&udev->requests_lock);
 		goto out;
 
 	case UI_END_FF_ERASE:
@@ -1071,14 +1087,18 @@ static long uinput_ioctl_handler(struct file *file, unsigned int cmd,
 			goto out;
 		}
 
+		spin_lock(&udev->requests_lock);
 		req = uinput_request_find(udev, ff_erase.request_id);
-		if (!req || req->code != UI_FF_ERASE) {
+		if (!req || req->code != UI_FF_ERASE || req->completed) {
+			spin_unlock(&udev->requests_lock);
 			retval = -EINVAL;
 			goto out;
 		}
 
 		req->retval = ff_erase.retval;
+		req->completed = true;
 		complete(&req->done);
+		spin_unlock(&udev->requests_lock);
 		goto out;
 	}
 
-- 
2.43.0


