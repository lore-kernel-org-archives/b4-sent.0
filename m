From: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
Date: Mon, 21 Dec 2026 13:41:00 +0530
Subject: [PATCH] drm/xe/guc: Return G2H credits when the CT is stopped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-xe-g2h-credits-v1-1-4d9055d852f3@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AQAxA0atI15qMSiRcRSyYFrVApohE3N1g+
 Rb/X2ASVAyq5IIgh5ouc0SWJuDHdh4ElaOBHBUZkcNTcKARfRDWzdDn7Ni1XJZUQIzWIL2e37B
 uftveTeK39wL3/QALeALucgAAAA==
X-Change-ID: 20261220-xe-g2h-credits-c3d0d0ad9926
To: intel-xe@lists.freedesktop.org
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Matthew Brost <matthew.brost@intel.com>, 
 Michal Wajdeczko <michal.wajdeczko@intel.com>, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840660; l=3542;
 i=learn.rahul.rai@gmail.com; s=20260822; h=from:subject:message-id;
 bh=3Ty0Do/6lWQQwbp7hxcQLUhyZdyelRf/+YjgXlevn2Y=;
 b=+NUI/lK4zPvPetNohKsagSrz4PF/mOkquODo9yLVKiLXuDjCzu/iaZA6o5QsIfAYGjx6dm2hB
 KVVpbRPwr66C3drFw6ehMhqJcDlIyC+tNvbCT7f7uejeemd71OC2ac+
X-Developer-Key: i=learn.rahul.rai@gmail.com; a=ed25519;
 pk=FKMDyIZj21KmruJbeSaCjxqun1AusvFUl0dM21tRMF4=
X-Endpoint-Received: by B4 Relay for learn.rahul.rai@gmail.com/20260822 with auth_id=970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

guc_ct_change_state() zeroes ct->g2h_outstanding when the CT is stopped,
but leaves ct->ctbs.g2h.info.space reduced by the credits that were
reserved for those G2H. Once nothing is outstanding, nothing will ever
give those credits back.

Until commit 16b6dd1a906f ("drm/xe/vf: Start CTs before resfix VF post
migration recovery") a stopped CT was only started again through
xe_guc_ct_enable(), whose guc_ct_ctb_g2h_init() re-initialised the
credits. That change added xe_guc_ct_restart(), which VF post-migration
recovery uses to start the CT again without touching the CTB state, so
the lost credits are now carried over. The H2Gs whose G2H was pending
are reverted and replayed by the submission code, and reserve their
credits a second time.

Every recovery with G2H in flight therefore lowers the G2H credits for
good, by GUC_CTB_HXG_MSG_MAX_LEN for each blocking send that was waiting
and by the G2H length for each fast send. Once the credits drop to the
size of a blocking send, the CT can no longer send one while nothing is
outstanding: guc_ct_send_wait_for_retry() does not sleep in that state,
because the wait for !ct->g2h_outstanding returns at once and no G2H is
there to free credits, so guc_ct_send_locked() retries forever while
holding ct->lock. The G2H worker and a GT reset then block on the same
lock.

Return all G2H credits at the point where g2h_outstanding is cleared.
Both locks are held there, and g2h_read() and __guc_ct_send_locked()
check ct->state under them, so no credit can be reserved or released
while the CT is stopped. The values are the ones guc_ct_ctb_g2h_init()
sets, and the ones xe_guc_ct_runtime_suspend() asserts.

The problem was found by reading the code and confirmed with a TLA+
model of the G2H credit accounting across stop and restart, checked
with the TLC model checker: without the change a blocking send can stop
making progress after two recoveries, and with it credit conservation
and progress hold. The issue has not been reproduced on hardware. The
change was built with W=1 and DRM_XE_DEBUG=y on x86_64 and passes
checkpatch.pl --strict. It has not been run.

The issue was found, and the model, this change and this message were
drafted, with the help of an AI coding assistant (Claude Code,
Anthropic), from a request to find a logic bug in the GuC CT code.

Fixes: 16b6dd1a906f ("drm/xe/vf: Start CTs before resfix VF post migration recovery")
Signed-off-by: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
---
 drivers/gpu/drm/xe/xe_guc_ct.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/gpu/drm/xe/xe_guc_ct.c b/drivers/gpu/drm/xe/xe_guc_ct.c
index 121955ac4abf..aa3600d1c6c5 100644
--- a/drivers/gpu/drm/xe/xe_guc_ct.c
+++ b/drivers/gpu/drm/xe/xe_guc_ct.c
@@ -641,6 +641,14 @@ static void guc_ct_change_state(struct xe_guc_ct *ct,
 		xe_pm_runtime_put(ct_to_xe(ct));
 	ct->g2h_outstanding = 0;
 
+	/*
+	 * No G2H is expected any more, so no G2H credit is reserved either.
+	 * xe_guc_ct_restart() keeps the CTB state, so return the credits here
+	 * or those reserved for the dropped G2H are lost for good.
+	 */
+	ct->ctbs.g2h.info.space = CIRC_SPACE(0, 0, CTB_G2H_BUFFER_DWORDS) -
+				  G2H_ROOM_BUFFER_DWORDS;
+
 	/*
 	 * WRITE_ONCE pairs with READ_ONCEs in xe_guc_ct_initialized and
 	 * xe_guc_ct_enabled.

---
base-commit: 7a89d49b66e199a4d7dce01f020c37ec93647c09
change-id: 20261220-xe-g2h-credits-c3d0d0ad9926

Best regards,
--  
Rahul Kumar Rai <learn.rahul.rai@gmail.com>

