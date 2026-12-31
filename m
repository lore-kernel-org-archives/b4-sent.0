From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 31 Dec 2026 19:05:11 +0000
Subject: [PATCH] dlm: validate lock status in recovery messages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-dlm-rcom-status-v1-1-84b4f433963a@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSQ6DMAxA0asgr2uJpAyCq6AuTDBgxKQ4VJUQd
 ydtl2/x/wnKXlihTk7w/BaVbY0wjwTcSOvAKF002NQWxj4NdvOC3m0LaqBwKDqinLOKWi5ziNX
 uuZfP79i8/tajndiF7wau6waOWwpHcwAAAA==
X-Change-ID: 20261231-dlm-rcom-status-caa5e49abe75
To: Alexander Aring <aahringo@redhat.com>, 
 David Teigland <teigland@redhat.com>
Cc: gfs2@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798743915; l=2192;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=AKuyMJQc11DopDVeNmkgweh/pVzrNDHKG8ML8O97Kxo=;
 b=91vKdV9KIG5c1g2g0gPweCECrdeU08dCEnxWXTjhioX7p7oFFAZVfzFdagci5pHsto1V9a2G9
 JFJ7n/OGTZMBAN74MiRrTZtC/Mn7EjMeHXs79PzIuA+OgvvLrBhTnW8
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dlm_recover_master_copy() passes rl_status from a received recovery
message to add_lkb() without checking it. add_lkb() handles only the
waiting, granted and convert states. Any other value reaches
DLM_ASSERT(0), which calls panic().

Commit 7bf1aca6d626 ("dlm: validate lock modes in recovery messages")
added checks for the lock modes in the same message. Check the status in
the same place and return -EINVAL if it is not one of the three states.

The bug was found, and the fix and this text were written, with AI
assistance (Claude). The fix was tested in a VM.

Fixes: e7fd41792fc0 ("[DLM] The core of the DLM for GFS2/CLVM")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Tested in a VM on mainline f69035c81d74 with a mounted GFS2. A message
with an invalid status panics the unpatched kernel. With the patch it is
refused with -EINVAL and the node keeps running. A message with a valid
status works as before. Not tested with a real corosync and dlm_controld
cluster.

"dlm: fix out-of-bounds read triggered by short rcom messages" v4 [1]
checks the length of these messages, not the status. The two do not
overlap.

[1] https://lore.kernel.org/r/20261214020849.550590-1-xuehaolin@uniontech.com
---
 fs/dlm/lock.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/fs/dlm/lock.c b/fs/dlm/lock.c
index 934afc93464f..02c87becc4e0 100644
--- a/fs/dlm/lock.c
+++ b/fs/dlm/lock.c
@@ -5560,6 +5560,12 @@ static int receive_rcom_lock_args(struct dlm_ls *ls, struct dlm_lkb *lkb,
 	    rl->rl_grmode < DLM_LOCK_IV || rl->rl_grmode > DLM_LOCK_EX)
 		return -EINVAL;
 
+	/* add_lkb() panics on a status that has no queue */
+	if (rl->rl_status != DLM_LKSTS_WAITING &&
+	    rl->rl_status != DLM_LKSTS_GRANTED &&
+	    rl->rl_status != DLM_LKSTS_CONVERT)
+		return -EINVAL;
+
 	lkb->lkb_nodeid = le32_to_cpu(rc->rc_header.h_nodeid);
 	lkb->lkb_ownpid = le32_to_cpu(rl->rl_ownpid);
 	lkb->lkb_remid = le32_to_cpu(rl->rl_lkid);

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-dlm-rcom-status-caa5e49abe75

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

