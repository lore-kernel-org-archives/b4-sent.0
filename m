From: Yashvardhan Saraf <bobmcd@tuta.io>
Date: Thu, 03 Dec 2026 19:42:46 +0530
Subject: [PATCH v2] ksmbd: bound the FileId reads of an unvalidated
 compound request
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-k2-ksmbd-get-file-ids-bound-v2-1-72f188fdf1cd@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/42OQQ6CMBBFr0Jm7RhaYgVX3sOwoO0AFW1NW4iGc
 HdbvIDLN3n//1khkDcU4FKs4GkxwTibgB8KUGNnB0KjEwMvuWC8rLA3b5w4TuEpNQ4U0+GRpYD
 SzVZj05+UqBjJWghILS9PKbIv3Nofh1neScVcm43RhOj8Z39hYdn7f21hyFDWvClJ67NU6hrn2
 B2Ng3bbti//9jem3gAAAA==
X-Change-ID: 20261203-fix-k2-ksmbd-get-file-ids-bound-9f5c631eb866
To: Namjae Jeon <linkinjeon@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, Tom Talpey <tom@talpey.com>, 
 ChenXiaoSong <chenxiaosong@chenxiaosong.com>, 
 Steve French <stfrench@microsoft.com>
Cc: Ian Bridges <icb@fastmail.org>, linux-cifs@vger.kernel.org, 
 stable@vger.kernel.org, Yashvardhan Saraf <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796307168; l=7243;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=GDQo7zJWKg+yfqpHaIvM7Nqs5zuQ2Bv4SjSkElhj/2E=;
 b=fdFttq9bxiyrSfKqriowI0u3r1zzpf9mh3t87l4hfLRHALxMu2QtAyMqQMkHPI66QfaeAUPdf
 XkwvC/FWeA9AFSt2PD41wbjFb9m+6oC+MpR3/Wz2QR1O6he+51GpiWB
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

init_chained_smb2_rsp() calls smb2_get_file_ids() on the request that was
just processed to find the FileId to inherit into the next request of a
related compound. The function reads the CtlCode of an IOCTL, the
StructureSize of an oplock break and the 16-byte FileId at a per-command
offset up to 104 bytes from the start of the SMB2 header, without checking
that this many bytes are part of the message.

For a request that went through ksmbd_verify_smb_message() that is
implied by the size validation. But __process_request() returns
SERVER_HANDLER_CONTINUE when check_conn_state() fires, before the
validation, and the compound is then still chained by
is_chained_smb2_message(), which only checks that the next 64-byte
header fits. An element that is, say, a QUERY_INFO with a small
NextCommand is then only guaranteed to contain its 64-byte header, and
the FileId is read up to 38 bytes past the end of the request buffer
(a heap or vmalloc object of the PDU size plus one byte). The value is
only stored in work->compound_fid and never returned to the client, so
this is an out-of-bounds read, not an information leak, and it needs the
connection state to change while the compound is being processed.

Pass the length of the current compound element to smb2_get_file_ids()
and return false when the fields it needs are not inside it. Both
callers use smb2_current_req_len(), moved above smb2_get_file_ids() for
this, which takes the length from NextCommand, or from the end of the
message for the last element. Both callers have already checked that
NextCommand against the PDU length. Requests that passed validation are
unaffected, since their fixed size covers the FileId.

This issue was found by manual code review with the help of an AI coding
assistant (Claude Opus 5.5), which also drafted this patch. It has been
compile-tested with W=1 on x86_64 allmodconfig on top of
ksmbd-for-next. I have not runtime-tested it myself and no reproducer was
built: the connection state has to flip inside a window of a few
microseconds.

Fixes: 318cd7461a7f ("ksmbd: inherit FileIds in related compound requests")
Fixes: 3f67e624e591 ("ksmbd: propagate failed command status in related compounds")
Cc: stable@vger.kernel.org
Signed-off-by: Yashvardhan Saraf <bobmcd@tuta.io>
---
Changes in v2:
- Reuse smb2_current_req_len(), moved above smb2_get_file_ids(), at both
  call sites instead of adding a new helper (Namjae).
- Rebased on ksmbd-for-next.
- Use my full name in the Signed-off-by line.
- Ian, I did not carry your Reviewed-by/Tested-by since the length now
  comes from NextCommand; please re-add them if v2 still looks right.
- Link to v1: https://patch.msgid.link/20261203-fix-k2-ksmbd-get-file-ids-bound-v1-1-b8290edd7bcc@tuta.io
---
 fs/smb/server/smb2pdu.c | 57 ++++++++++++++++++++++++++++++++-----------------
 1 file changed, 37 insertions(+), 20 deletions(-)

diff --git a/fs/smb/server/smb2pdu.c b/fs/smb/server/smb2pdu.c
index 0e0946bd5684..a7bf61a6fd6a 100644
--- a/fs/smb/server/smb2pdu.c
+++ b/fs/smb/server/smb2pdu.c
@@ -457,8 +457,30 @@ int smb2_set_rsp_credits(struct ksmbd_work *work)
 	return 0;
 }
 
-static bool smb2_get_file_ids(struct smb2_hdr *hdr, u64 *volatile_id,
-			      u64 *persistent_id)
+/**
+ * smb2_current_req_len() - return the current compound request element size
+ * @work: request work item
+ * @hdr: current SMB2 header
+ *
+ * Return: current request element length measured from the SMB2 header
+ */
+static unsigned int smb2_current_req_len(struct ksmbd_work *work,
+					 struct smb2_hdr *hdr)
+{
+	if (hdr->NextCommand)
+		return le32_to_cpu(hdr->NextCommand);
+	return get_rfc1002_len(work->request_buf) -
+		work->next_smb2_rcv_hdr_off;
+}
+
+/*
+ * @len is the number of valid bytes starting at @hdr. A compounded request
+ * that was not validated (check_conn_state() skips the validation) is only
+ * known to contain a full SMB2 header, so do not read the FileId, or the
+ * fields that decide where it is, beyond @len.
+ */
+static bool smb2_get_file_ids(struct smb2_hdr *hdr, unsigned int len,
+			      u64 *volatile_id, u64 *persistent_id)
 {
 	unsigned int offset;
 
@@ -481,6 +503,10 @@ static bool smb2_get_file_ids(struct smb2_hdr *hdr, u64 *volatile_id,
 	case SMB2_IOCTL: {
 		struct smb2_ioctl_req *req = (struct smb2_ioctl_req *)hdr;
 
+		if (len < offsetof(struct smb2_ioctl_req, CtlCode) +
+			  sizeof(req->CtlCode))
+			return false;
+
 		switch (le32_to_cpu(req->CtlCode)) {
 		case FSCTL_DFS_GET_REFERRALS:
 		case FSCTL_DFS_GET_REFERRALS_EX:
@@ -505,6 +531,8 @@ static bool smb2_get_file_ids(struct smb2_hdr *hdr, u64 *volatile_id,
 		offset = offsetof(struct smb2_set_info_req, PersistentFileId);
 		break;
 	case SMB2_OPLOCK_BREAK:
+		if (len < offsetof(struct smb2_oplock_break, OplockLevel))
+			return false;
 		if (((struct smb2_oplock_break *)hdr)->StructureSize !=
 		    cpu_to_le16(OP_BREAK_STRUCT_SIZE_20))
 			return false;
@@ -514,6 +542,9 @@ static bool smb2_get_file_ids(struct smb2_hdr *hdr, u64 *volatile_id,
 		return false;
 	}
 
+	if (len < offset + sizeof(*persistent_id) + sizeof(*volatile_id))
+		return false;
+
 	/* FileId contains consecutive persistent and volatile opaque values. */
 	memcpy(persistent_id, (char *)hdr + offset, sizeof(*persistent_id));
 	memcpy(volatile_id, (char *)hdr + offset + sizeof(*persistent_id),
@@ -534,7 +565,8 @@ bool smb2_check_compound_fid(struct ksmbd_work *work)
 
 	if (!work->compound_fid_missing &&
 	    !work->compound_fid_present &&
-	    smb2_get_file_ids(req, &volatile_id, &persistent_id))
+	    smb2_get_file_ids(req, smb2_current_req_len(work, req),
+			      &volatile_id, &persistent_id))
 		work->compound_fid_missing = true;
 
 	if (!work->compound_fid_missing)
@@ -561,7 +593,8 @@ static void init_chained_smb2_rsp(struct ksmbd_work *work)
 	u64 volatile_id = KSMBD_NO_FID, persistent_id = KSMBD_NO_FID;
 	bool req_has_fid;
 
-	req_has_fid = smb2_get_file_ids(req, &volatile_id, &persistent_id);
+	req_has_fid = smb2_get_file_ids(req, smb2_current_req_len(work, req),
+					&volatile_id, &persistent_id);
 	/* A failed CREATE is handled through compound_status instead. */
 	work->compound_fid_present = req_has_fid || req->Command == SMB2_CREATE;
 	if (!work->compound_fid_present) {
@@ -9914,22 +9947,6 @@ struct smb2_rdma_write_transform {
 	__le32 channel;
 };
 
-/**
- * smb2_current_req_len() - return the current compound request element size
- * @work: request work item
- * @hdr: current SMB2 header
- *
- * Return: current request element length measured from the SMB2 header
- */
-static unsigned int smb2_current_req_len(struct ksmbd_work *work,
-					 struct smb2_hdr *hdr)
-{
-	if (hdr->NextCommand)
-		return le32_to_cpu(hdr->NextCommand);
-	return get_rfc1002_len(work->request_buf) -
-		work->next_smb2_rcv_hdr_off;
-}
-
 /**
  * check_rdma_desc() - validate an RDMA descriptor array
  * @desc: descriptor array

---
base-commit: 33f78e2b45551d669ca525bed3a644339d5d5db0
change-id: 20261203-fix-k2-ksmbd-get-file-ids-bound-9f5c631eb866

Best regards,
--  
Yashvardhan Saraf <bobmcd@tuta.io>

