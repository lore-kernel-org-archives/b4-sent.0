From: Peder Bergan <peder.bergan@gmail.com>
Date: Thu, 31 Dec 2026 16:05:28 +0100
Subject: [PATCH] ipc/msg: avoid rotating the sender list when no message
 fits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-perf-msg-sender-order-v1-1-f9bb08f0055e@gmail.com>
X-B4-Tracking: v=1; b=H4sIADdvNmsC/yWMwQrCMBBEf6Xs2cUmLSL+inhItps2gmnZVRFK/
 73Zehl4w8xbQVkyK9yaFYS/WfNcKrhTAzSFMjLmoTL41l+c7xwuLAlfOqJyGVhwFkvXp2v0PcW
 WAtTvIpzy7/DeH3/WT3wyvU1mixiUMUooNFllWtedrYVt2wEXm20rlwAAAA==
X-Change-ID: 20261231-perf-msg-sender-order-14f8b24cb0ca
To: Andrew Morton <akpm@linux-foundation.org>
Cc: Manfred Spraul <manfred@colorfullife.com>, 
 Davidlohr Bueso <dave@stgolabs.net>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798729532; l=2383;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=3PIBI9N85do4Gk8JmY3s54NaoBLBNEayIBNYJgooOwQ=;
 b=W/Wc9MH8TB4BBoATORHGGmpG7oqklEfEtkpP/rx1bAJ8aunxyxertPFgMoMS4onrERxNKf9nV
 FFw4XCFu/CHBlLJK+vCflA61uFmxfLkvSgflQD2ioVpaZI/k6tnwGNH
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a receive frees too little space for any sender, ss_wakeup()
moves every sender to the tail under the queue lock and ends up
with the original list.

Move eligible senders before the first blocked sender instead.
This preserves wakeup order and avoids all moves when none fit.
It can move more entries when only the first sender is blocked.

I filled a 4 KiB queue and repeatedly received and replaced a
one-byte message while larger sends waited. Across 12 pairs of
single-vCPU x86-64 KVM boots, median paired time per receive and
send fell by 12% with 64 senders and 15% with 128.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 ipc/msg.c | 30 ++++++++----------------------
 1 file changed, 8 insertions(+), 22 deletions(-)

diff --git a/ipc/msg.c b/ipc/msg.c
index 16311632c8a6f1..056bdb842e56fb 100644
--- a/ipc/msg.c
+++ b/ipc/msg.c
@@ -214,33 +214,19 @@ static void ss_wakeup(struct msg_queue *msq,
 		      struct wake_q_head *wake_q, bool kill)
 {
 	struct msg_sender *mss, *t;
-	struct task_struct *stop_tsk = NULL;
+	struct list_head *first_blocked = NULL;
 	struct list_head *h = &msq->q_senders;
 
 	list_for_each_entry_safe(mss, t, h, list) {
-		if (kill)
+		if (kill) {
 			mss->list.next = NULL;
-
-		/*
-		 * Stop at the first task we don't wakeup,
-		 * we've already iterated the original
-		 * sender queue.
-		 */
-		else if (stop_tsk == mss->tsk)
-			break;
-		/*
-		 * We are not in an EIDRM scenario here, therefore
-		 * verify that we really need to wakeup the task.
-		 * To maintain current semantics and wakeup order,
-		 * move the sender to the tail on behalf of the
-		 * blocked task.
-		 */
-		else if (!msg_fits_inqueue(msq, mss->msgsz)) {
-			if (!stop_tsk)
-				stop_tsk = mss->tsk;
-
-			list_move_tail(&mss->list, &msq->q_senders);
+		} else if (!msg_fits_inqueue(msq, mss->msgsz)) {
+			if (!first_blocked)
+				first_blocked = &mss->list;
 			continue;
+		} else if (first_blocked) {
+			/* Preserve order within each group, eligible first. */
+			list_move_tail(&mss->list, first_blocked);
 		}
 
 		wake_q_add(wake_q, mss->tsk);

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-perf-msg-sender-order-14f8b24cb0ca

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

