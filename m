From: Akshai M <akshai.m@analog.com>
Date: Sat, 02 Jan 2027 00:04:56 +0100
Subject: [PATCH] xen/xenbus: fix lost wake-up in late Xenstore init
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xenbus-late-init-wakeup-v1-1-2b1345470203@analog.com>
X-B4-Tracking: v=1; b=H4sIABcxOGsC/yXMwQrCMBCE4Vcpe3YhiYdaX0U8pHGiqxJLNtFC6
 bs36vFjmH8hRRYoHbuFMt6i8koNdtdRuPl0BculmZxxvbHG8ow0VuWnL21KUvjjH6gTHwbs4RD
 DECO195QRZf6VT+e/tY53hPLN0bpubKPtG3sAAAA=
X-Change-ID: 20270101-xenbus-late-init-wakeup-89e3e2efc9ff
To: Juergen Gross <jgross@suse.com>, 
 Stefano Stabellini <sstabellini@kernel.org>, 
 Oleksandr Tyshchenko <oleksandr_tyshchenko@epam.com>
Cc: Boris Ostrovsky <boris.ostrovsky@oracle.com>, 
 Luca Miccio <lucmiccio@gmail.com>, xen-devel@lists.xenproject.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Akshai M <akshai.m@analog.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798844699; l=5006;
 i=akshai.m@analog.com; s=20270101; h=from:subject:message-id;
 bh=6tSlLs8NNEIF8AWKXtwzDyPbGKL91D7RIrGRcdDnigE=;
 b=5u28MSDYkGUiExxAXyCgxVVo4+BVpB9llXAsfTEXnzTuMPXe0R7oXcw5+qsgfJDrG+JSdlJrr
 RxmXX2XcbgvCE2dASnMUlvWzKNpdfDfzWD9KZNq31eAfTlRtK9kjLCK
X-Developer-Key: i=akshai.m@analog.com; a=ed25519;
 pk=/8FMQRm6MZnE7pZdhW+1ftGbcZoGuhNf6NRXR7ZdKJE=
X-Endpoint-Received: by B4 Relay for akshai.m@analog.com/20270101 with auth_id=2079
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A dom0less guest gets its Xenstore after boot: the domain running the
Xenstore server connects it and notifies the guest through the Xenstore
event channel. xenbus_init() binds xenbus_late_init() to that channel,
and xenbus_probe_initcall() starts xenbus_probe_thread(), which sleeps
on xb_waitq and calls xenbus_probe() once it is woken, normally by
xenbus_late_init().

The thread sleeps without testing a condition, and it is started (device
initcall) after the handler has been bound (postcore initcall). If the
notification arrives before the thread has called prepare_to_wait(), the
wake-up is lost. The thread then sleeps until something else wakes
xb_waitq, here the first request from user space through
/dev/xen/xenbus.

xenbus_probe() and xs_init() then run with user space already talking
to Xenstore. xs_init() ends with xs_reset_watches(), and a Xenstore
server that offers XS_RESET_WATCHES then drops all watches of the
domain, including the one user space has just set.

This was seen in a dom0less driver domain (Linux 6.12.25, Xen
4.19-unstable, Raspberry Pi 5): "xl devd" lost its watch on the backend
directory, and a guest created later got neither disk nor network.

Record in xenbus_late_init() that the notification has been seen, and
do not sleep in xenbus_probe_thread() if it has. The XS_LOCAL case is
not affected, as the flag is never set there.

Fixes: 5b3353949e89 ("xen: add support for initializing xenstore later as HVM domain")
Cc: stable@vger.kernel.org
Signed-off-by: Akshai M <akshai.m@analog.com>
---
Without the patch, in all 4 boots in which the notification came before
the thread was waiting, xenbus_probe() ran only when "xl devd" started,
about 6.4 s into the boot, and "xl devd" lost its watch. The 7 boots in
which the thread was waiting first were fine. The control domain here
connects Xenstore within the first half second of the guest's boot.

Tested on Linux 6.12.25 (Raspberry Pi kernel), where this applies with
line offsets only. In 3 boots in which the notification came before the
thread was waiting, xenbus_probe() ran about 0.4 s into the boot instead
of about 6.4 s, "xl devd" kept its watch, and a guest created afterwards
got its disk from the driver domain and booted.

The race can be forced with an msleep(2000) before kthread_run() in
xenbus_probe_initcall(). With only that delay, "xl devd" lost its watch
in 3 boots of 3. With the delay and this patch it kept its watch in 3
boots of 3, and xenbus_probe() ran right after the delay.

On this tree the patch is compile-tested for arm64 and x86_64
(defconfig + xen.config, W=1).

This setup is not the usual one: the control domain is Zephyr, with
the Xenstore server of xen-troops zephyr-xenlib, and that is why
Xenstore is connected so early.

With a Linux dom0, xenstored and init-dom0less the race is in the code
as well, but I expect it to stay hidden there: dom0 connects the guests
only once it has booted, and the guest's thread is waiting by then.

The race was found during bring-up of a Xen platform on the Raspberry
Pi 5. LLM tools (Claude) were used to track it down, to draft the patch
and its description, and to run the tests. I have reviewed the change
and the results.
---
 drivers/xen/xenbus/xenbus_probe.c | 15 ++++++++++++++-
 1 file changed, 14 insertions(+), 1 deletion(-)

diff --git a/drivers/xen/xenbus/xenbus_probe.c b/drivers/xen/xenbus/xenbus_probe.c
index 9a8c83326f91..c80b97b6c23a 100644
--- a/drivers/xen/xenbus/xenbus_probe.c
+++ b/drivers/xen/xenbus/xenbus_probe.c
@@ -66,6 +66,8 @@
 
 
 static int xs_init_irq = -1;
+/* Set by xenbus_late_init() once it has seen a valid Xenstore page. */
+static bool xs_late_init_seen;
 int xen_store_evtchn;
 EXPORT_SYMBOL_GPL(xen_store_evtchn);
 
@@ -848,9 +850,15 @@ static int xenbus_probe_thread(void *unused)
 	/*
 	 * We actually just want to wait for *any* trigger of xb_waitq,
 	 * and run xenbus_probe() the moment it occurs.
+	 *
+	 * The trigger from xenbus_late_init() may have come before this
+	 * thread was ready to wait. That wake-up found no waiter and is
+	 * lost, so do not sleep in that case.
 	 */
 	prepare_to_wait(&xb_waitq, &w, TASK_INTERRUPTIBLE);
-	schedule();
+	/* Pairs with smp_store_release() in xenbus_late_init(). */
+	if (!smp_load_acquire(&xs_late_init_seen))
+		schedule();
 	finish_wait(&xb_waitq, &w);
 
 	DPRINTK("probing");
@@ -986,6 +994,11 @@ static irqreturn_t xenbus_late_init(int irq, void *unused)
 		return IRQ_HANDLED;
 	xen_store_gfn = (unsigned long)v;
 
+	/*
+	 * Pairs with smp_load_acquire() in xenbus_probe_thread(): a thread
+	 * that sees the flag set also sees xen_store_gfn.
+	 */
+	smp_store_release(&xs_late_init_seen, true);
 	wake_up(&xb_waitq);
 	return IRQ_HANDLED;
 }

---
base-commit: 937f44def44a11fe79880dffaf2e2f88011178a1
change-id: 20270101-xenbus-late-init-wakeup-89e3e2efc9ff

Best regards,
--  
Akshai M <akshai.m@analog.com>

