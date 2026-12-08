From: Andreas Claesson <andreas@aclaesson.com>
Date: Tue, 08 Dec 2026 21:33:20 +0000
Subject: [PATCH v5] ksmbd: build a response when the connection state stops
 a request
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ksmbd-conn-state-rsp-v5-1-4772b740f4c3@aclaesson.com>
X-B4-Tracking: v=1; b=H4sIAJ93GGsC/4XNwW7DIBAE0F+JOJcIFjBOTvmPKAcM64a2gYh1r
 FaR/z04vVhVrB5HmnlzZ4QlIrH95s4KjpFiTjWYtw3zZ5fekcdQMwMBjQQh+SddusB9TonT4Ab
 kha5cWehDaxrrULA6vRbs4/eTPZ5+M926D/TDbM2Nc6Qhl5/n7yjn3j8Xo+SS75xqg7GuE8Ecn
 P9ySJTT1ucLm29GWEKwAkGFhDEYYAdKh/AKUktIr0CqQp1QqHwrrVYvIb2E7AqkK9R72wIoL4x
 r/kLTND0AeqfKhKkBAAA=
X-Change-ID: 20261201-ksmbd-conn-state-rsp-372fd8567ae0
To: Namjae Jeon <linkinjeon@kernel.org>
Cc: linux-kernel@vger.kernel.org, 
 ChenXiaoSong <chenxiaosong@chenxiaosong.com>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, Tom Talpey <tom@talpey.com>, 
 Ian Bridges <icb@fastmail.org>, linux-cifs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796765600; l=16033;
 i=andreas@aclaesson.com; s=20261109; h=from:subject:message-id;
 bh=l4ryise4FRRVMsWbgv/A3dourefSlmar75UAJ2+gPfQ=;
 b=6ILgG+S8BtNovoyrnMoOWLMHMlluJUpTbfQrRINErCVEetyIOxAceo8jU/odV3Y8FdN12ZF4A
 rkLflIRiP5EBjtmBPoXQG/ryb7wJtq7pmNOKqt+toUSv+RYw6imgfAA
X-Developer-Key: i=andreas@aclaesson.com; a=ed25519;
 pk=oC+38UX0rqcrEjNMgnKAF1zmrTUMbQ2aH/P5Z4TZOIQ=
X-Endpoint-Received: by B4 Relay for andreas@aclaesson.com/20261109 with auth_id=1465
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__process_request() does not run a request when the connection is
exiting or needs to reconnect. check_conn_state() then writes
STATUS_CONNECTION_DISCONNECTED at the start of the response buffer,
through a struct smb_hdr, which is the SMB1 header, and
__process_request() returns SERVER_HANDLER_CONTINUE, so
__handle_ksmbd_work() goes on to set the credits and to decide whether
to sign the response.

Since commit e2b76ab8b5c9 ("ksmbd: add support for read compound") a
response is only sent if it is pinned with ksmbd_iov_pin_rsp(), and
check_conn_state() does not pin one.

For a single request nothing is sent. On a session that does not
require signing nothing is signed either, because the command value
that is passed to is_sign_req() has not been read yet and is still
zero, which smb2_is_sign_req() takes for a NEGOTIATE.

For a later command of a compound, that value is still the one of the
previous command, so a signed compound is signed. The status is not in
the response of that command either: with the SMB1 layout it overwrites
part of StructureSize, CreditCharge and the low byte of Status in the
header of the first response. The signing code then does not find the
response it is asked to sign:

  WARNING: fs/smb/server/smb2pdu.c:13151 at smb2_get_sign_rsp_iov+0x13d/0x260
  Workqueue: ksmbd-io handle_ksmbd_work
  Call Trace:
   smb3_set_sign_rsp+0x2ba/0x510
   handle_ksmbd_work+0x10a2/0x27a0

A client with a session can trigger this. One connection sends a signed
compound of a LOCK that blocks and a NEGOTIATE. A second connection
then sends a SESSION_SETUP with the PreviousSessionId of that session.
destroy_previous_session() marks the first connection as
KSMBD_SESS_NEED_RECONNECT and wakes the blocked LOCK, and the NEGOTIATE
that follows it is stopped by check_conn_state(). A second NEGOTIATE on
the connection of the compound, which sets it exiting, has the same
effect on the command after the blocked LOCK.

Build the response with the set_rsp_status() operation, which writes
the status into the response of the current command and pins an error
response, and return SERVER_HANDLER_ABORT, as the other early error
paths of __process_request() do. This skips the credit and signing
steps of __handle_ksmbd_work(), which must not run for a request whose
MessageId, CreditCharge and signature have not been checked.

If the request is signed or encrypted, validate it, and check the
signature of a signed one, against its session, which must be valid and
the one named in the request. Validation uses the MessageId, so such a
request is charged and granted credits like any other, and its response
is signed, or encrypted with the key of the session.

Any other request is not validated or charged, and its response is not
signed. It carries the credits that the earlier commands of a compound
were granted.

A single request that is signed or encrypted, or whose session requires
signing, gets no response if it could not be verified. That includes a
signed or encrypted SESSION_SETUP, which has no session at this point.
If such a request was validated, its charge is taken off the total, so
that the total stays in step with the sequence window. A later command
of a compound is still answered: the previous response already points
to it.

Move the handling of the last response of a compound out of
is_chained_smb2_message() into smb2_end_compound_rsp(), so that it can
be used here before signing.

Fixes: e2b76ab8b5c9 ("ksmbd: add support for read compound")
Assisted-by: Claude:claude-mythos-5-2
Signed-off-by: Andreas Claesson <andreas@aclaesson.com>
---
Found with syzkaller, using local descriptions for ksmbd.

Tested on ksmbd-for-next (87ff512becd4) in QEMU with KASAN, with the
reproducer from the commit message and variants of it.

Without the patch: the warning above, and only the LOCK response is
sent, with status 0xc00000c0 instead of 0xc000007e.

With the patch: no warning. The LOCK response (0xc000007e) is followed
by one STATUS_CONNECTION_DISCONNECTED response:

- NEGOTIATE, also with a wrong signature or a CreditCharge of 65535:
  not signed, 64 credits (those of the LOCK)
- ECHO with a valid signature: signed, the signature verifies, 128
  credits (those of the LOCK and its own)
- ECHO with a wrong signature: not signed, 64 credits
- encrypted compound with an ECHO: both responses are encrypted, 128
  credits

A single request only gets here if it is already queued when the state
changes, so it was tested with a kernel that delays every ECHO and
every signed or encrypted SESSION_SETUP by 1.5 s in
__handle_ksmbd_work() (test only):

- signed ECHO: signed, the signature verifies, 64 credits
- ECHO with a wrong signature: no response
- unsigned ECHO: not signed, 0 credits
- unsigned ECHO on a session that requires signing: no response
- signed ECHO on that session: signed, the signature verifies
- encrypted ECHO: encrypted, 64 credits
- signed SESSION_SETUP: no response
- encrypted SESSION_SETUP: no response

A failure to pin the error response and a failure to set the credits
were forced with a test-only change. A single request then gets no
response. After a credit failure a later command of a compound is
answered unsigned, and after a pin failure the compound gets no
response. In all cases above, total_credits was equal to the number of
sequence numbers left in the window after the request.

Not tested: a signed request on a session that is still in progress.

As in v4, a later command of a compound that cannot be verified is
still answered, unsigned.
---
Changes in v5:
- Send no response to a single signed or encrypted SESSION_SETUP, which
  has no session here. v4 answered it unsigned or in plaintext (Ian
  Bridges, Sashiko).
- Validate and charge an encrypted request like a signed one (Sashiko).
- Send no response to a single verified request whose credits cannot
  be set, instead of an unsigned one (Sashiko).
- Take the charge of a validated request off total_credits when it is
  not answered through smb2_set_rsp_credits() (Sashiko).
- Read the session state with smp_load_acquire() (Sashiko).
- Link to v4: https://patch.msgid.link/20261207-ksmbd-conn-state-rsp-v4-1-fc78223c05a6@aclaesson.com

Changes in v4 (all from the Sashiko review of v3):
- Charge a validated request and grant its credits as usual. Validation
  uses its MessageId, so v3 left total_credits out of step with the
  sequence window.
- Sign only for a valid session that is the one named in the request.
- Stop when the error response could not be pinned.
- Link to v3: https://patch.msgid.link/20261204-ksmbd-conn-state-rsp-v3-1-b03e3c81743d@aclaesson.com

Changes in v3:
- Do not charge the stopped request, and return the credits that the
  earlier commands of a compound were granted in its response (Namjae).
- Sign the response if the request is signed, after the request has
  been validated and its signature checked. Send no response to a
  single request that cannot be authenticated (Namjae).
- Move the handling of the last response of a compound from
  is_chained_smb2_message() into smb2_end_compound_rsp(), and use it
  for the response to the stopped request.
- Link to v2: https://patch.msgid.link/20261202-ksmbd-conn-state-rsp-v2-1-055ed29234dd@aclaesson.com

Changes in v2:
- Stop processing the work after the error response is built, so that
  the credit and signing steps do not run for a request that was not
  verified. v1 signed the response to a stopped command without checking
  its signature, and pinned the error response twice when the credit
  step failed. Both were found by the Sashiko review and confirmed by
  Ian Bridges.
- Link to v1: https://patch.msgid.link/20261201-ksmbd-conn-state-rsp-v1-1-9a38d57ab0d5@aclaesson.com
---
 fs/smb/server/server.c  | 116 +++++++++++++++++++++++++++++++++++++++++++-----
 fs/smb/server/smb2pdu.c |  45 ++++++++++++-------
 fs/smb/server/smb2pdu.h |   1 +
 3 files changed, 134 insertions(+), 28 deletions(-)

diff --git a/fs/smb/server/server.c b/fs/smb/server/server.c
index 962f12e969ba..c58d7f4080f5 100644
--- a/fs/smb/server/server.c
+++ b/fs/smb/server/server.c
@@ -96,15 +96,8 @@ char *ksmbd_work_group(void)
  */
 static inline int check_conn_state(struct ksmbd_work *work)
 {
-	struct smb_hdr *rsp_hdr;
-
-	if (ksmbd_conn_exiting(work->conn) ||
-	    ksmbd_conn_need_reconnect(work->conn)) {
-		rsp_hdr = smb_get_msg(work->response_buf);
-		rsp_hdr->Status.CifsError = STATUS_CONNECTION_DISCONNECTED;
-		return 1;
-	}
-	return 0;
+	return ksmbd_conn_exiting(work->conn) ||
+	       ksmbd_conn_need_reconnect(work->conn);
 }
 
 /*
@@ -167,6 +160,105 @@ static int ksmbd_set_failed_rsp_credits(struct ksmbd_work *work)
 	return 0;
 }
 
+/*
+ * A request that was validated has used its MessageId. If it is not
+ * answered through smb2_set_rsp_credits(), take its credits off the total
+ * here, so that the total stays in step with the sequence window.
+ */
+static void ksmbd_charge_req_credits(struct ksmbd_work *work)
+{
+	struct smb2_hdr *hdr = ksmbd_req_buf_next(work);
+	struct ksmbd_conn *conn = work->conn;
+	unsigned short charge;
+
+	if (hdr->Command == SMB2_CANCEL)
+		return;
+
+	charge = max_t(unsigned short, le16_to_cpu(hdr->CreditCharge), 1);
+	spin_lock(&conn->credits_lock);
+	if (charge <= conn->total_credits)
+		conn->total_credits -= charge;
+	spin_unlock(&conn->credits_lock);
+}
+
+/*
+ * The connection state stops this request before it is validated. Answer
+ * it with STATUS_CONNECTION_DISCONNECTED.
+ *
+ * A request that is signed or encrypted is validated, and a signed one has
+ * its signature checked, against its session, which must be valid and the
+ * one named in the request. Then the request has used its MessageId, so it
+ * is charged and granted credits like any other request, and the response
+ * is signed, or encrypted by the caller.
+ *
+ * Any other request is not validated and not charged, and its response is
+ * not signed. The response ends the work, so it carries the credits that
+ * the earlier commands of a compound were granted.
+ *
+ * A single request that is signed or encrypted, or whose session requires
+ * signing, gets no response if it could not be verified. This includes a
+ * SESSION_SETUP, which has no session here. A later command of a compound
+ * is still answered: the previous response already points to a next one,
+ * and dropping the message would also drop the responses to the commands
+ * before it.
+ */
+static void ksmbd_conn_state_rsp(struct ksmbd_work *work)
+{
+	struct ksmbd_conn *conn = work->conn;
+	struct ksmbd_session *sess = work->sess;
+	bool signed_req = false, charged = false, verified = false;
+	struct smb2_hdr *hdr;
+
+	if (conn->ops->is_sign_req)
+		signed_req = conn->ops->is_sign_req(work,
+						    conn->ops->get_cmd_val(work));
+
+	/*
+	 * Pairs with smp_store_release() in smb2_sess_setup(): the keys are
+	 * set before the session becomes valid.
+	 */
+	if (sess && smp_load_acquire(&sess->state) == SMB2_SESSION_VALID &&
+	    (work->encrypted ? sess->enc : signed_req)) {
+		u64 sess_id;
+
+		hdr = ksmbd_req_buf_next(work);
+		sess_id = le64_to_cpu(hdr->SessionId);
+		if ((sess_id == sess->id || sess_id == ULLONG_MAX) &&
+		    !ksmbd_verify_smb_message(work)) {
+			charged = true;
+			verified = work->encrypted ||
+				   conn->ops->check_sign_req(work);
+		}
+	}
+
+	if (!verified && !work->next_smb2_rcv_hdr_off &&
+	    (signed_req || work->encrypted || (sess && sess->sign)))
+		work->send_no_response = 1;
+	else
+		conn->ops->set_rsp_status(work, STATUS_CONNECTION_DISCONNECTED);
+
+	if (verified && !work->send_no_response) {
+		if (!ksmbd_set_failed_rsp_credits(work)) {
+			charged = false;
+		} else {
+			verified = false;
+			if (!work->next_smb2_rcv_hdr_off)
+				work->send_no_response = 1;
+		}
+	}
+	if (charged)
+		ksmbd_charge_req_credits(work);
+
+	if (work->send_no_response || !conn->ops->set_rsp_credits)
+		return;
+
+	smb2_end_compound_rsp(work);
+	hdr = ksmbd_resp_buf_curr(work);
+	hdr->CreditRequest = cpu_to_le16(work->credits_granted);
+	if (verified && !work->encrypted)
+		conn->ops->set_sign_rsp(work);
+}
+
 #define SERVER_HANDLER_CONTINUE		0
 #define SERVER_HANDLER_ABORT		1
 
@@ -178,8 +270,10 @@ static int __process_request(struct ksmbd_work *work, struct ksmbd_conn *conn,
 	bool signed_req;
 	int ret;
 
-	if (check_conn_state(work))
-		return SERVER_HANDLER_CONTINUE;
+	if (check_conn_state(work)) {
+		ksmbd_conn_state_rsp(work);
+		return SERVER_HANDLER_ABORT;
+	}
 
 	if (ksmbd_verify_smb_message(work)) {
 		conn->ops->set_rsp_status(work, STATUS_INVALID_PARAMETER);
diff --git a/fs/smb/server/smb2pdu.c b/fs/smb/server/smb2pdu.c
index 89aad1acb370..75045b3db8d5 100644
--- a/fs/smb/server/smb2pdu.c
+++ b/fs/smb/server/smb2pdu.c
@@ -676,6 +676,32 @@ static bool smb2_compound_has_failed(struct ksmbd_work *work,
 	return true;
 }
 
+/**
+ * smb2_end_compound_rsp() - finish the last response of a compound
+ * @work:	smb work containing the response buffer
+ *
+ * The response that was built last is the last one of a compound, also when
+ * the compound ends early. Align it to 8 bytes and make it the current
+ * response, which is the one the caller signs. A single response is left as
+ * it is.
+ */
+void smb2_end_compound_rsp(struct ksmbd_work *work)
+{
+	unsigned int len;
+
+	if (!work->next_smb2_rcv_hdr_off)
+		return;
+
+	len = ALIGN(get_rfc1002_len(work->response_buf), 8);
+	len = len - get_rfc1002_len(work->response_buf);
+	if (len) {
+		ksmbd_debug(SMB, "padding len %u\n", len);
+		work->iov[work->iov_idx].iov_len += len;
+		inc_rfc1001_len(work->response_buf, len);
+	}
+	work->curr_smb2_rsp_hdr_off = work->next_smb2_rsp_hdr_off;
+}
+
 /**
  * is_chained_smb2_message() - check for chained command
  * @work:	smb work containing smb request buffer
@@ -685,7 +711,7 @@ static bool smb2_compound_has_failed(struct ksmbd_work *work,
 bool is_chained_smb2_message(struct ksmbd_work *work)
 {
 	struct smb2_hdr *hdr = smb_get_msg(work->request_buf);
-	unsigned int len, next_cmd;
+	unsigned int next_cmd;
 
 	if (hdr->ProtocolId != SMB2_PROTO_NUMBER)
 		return false;
@@ -727,22 +753,7 @@ bool is_chained_smb2_message(struct ksmbd_work *work)
 	}
 
 last_rsp:
-	if (work->next_smb2_rcv_hdr_off) {
-		/*
-		 * This is the last response of a compound, also when the
-		 * compound ends early because the next command does not fit.
-		 * Align it to 8 bytes and make it the current response, which
-		 * is the one the caller signs.
-		 */
-		len = ALIGN(get_rfc1002_len(work->response_buf), 8);
-		len = len - get_rfc1002_len(work->response_buf);
-		if (len) {
-			ksmbd_debug(SMB, "padding len %u\n", len);
-			work->iov[work->iov_idx].iov_len += len;
-			inc_rfc1001_len(work->response_buf, len);
-		}
-		work->curr_smb2_rsp_hdr_off = work->next_smb2_rsp_hdr_off;
-	}
+	smb2_end_compound_rsp(work);
 	return false;
 }
 
diff --git a/fs/smb/server/smb2pdu.h b/fs/smb/server/smb2pdu.h
index 3edd7747b96f..d454f9813b97 100644
--- a/fs/smb/server/smb2pdu.h
+++ b/fs/smb/server/smb2pdu.h
@@ -386,6 +386,7 @@ int init_smb2_rsp_hdr(struct ksmbd_work *work);
 bool smb2_check_compound_fid(struct ksmbd_work *work);
 int smb2_allocate_rsp_buf(struct ksmbd_work *work);
 bool is_chained_smb2_message(struct ksmbd_work *work);
+void smb2_end_compound_rsp(struct ksmbd_work *work);
 int init_smb2_neg_rsp(struct ksmbd_work *work);
 void smb2_set_err_rsp(struct ksmbd_work *work);
 int smb2_check_user_session(struct ksmbd_work *work);

---
base-commit: 87ff512becd45a08c44fd47a9f03e607af9ef6bd
change-id: 20261201-ksmbd-conn-state-rsp-372fd8567ae0

Best regards,
--  
Andreas Claesson <andreas@aclaesson.com>

