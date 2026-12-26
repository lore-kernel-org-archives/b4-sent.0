From: Andreas Claesson <andreas@aclaesson.com>
Date: Sat, 26 Dec 2026 06:10:15 +0000
Subject: [PATCH v11] ksmbd: build a response when the connection state
 stops a request
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ksmbd-conn-state-rsp-v11-1-bb2f61fc3d60@aclaesson.com>
X-B4-Tracking: v=1; b=H4sIAEZaL2sC/4XSzU7DMAwH8FdBPRMU20mdcuI9EId8lRVYOzVlA
 k17d9JxiVAijo6cn/9yculSXKeYuse7S7fG85SmZc4FwP1d5w92fo1iCvmgQ4k9oATxno4uCL/
 Ms0ib3aJY00kQ4xiM7tlG2eWrpzWO09fNfX75rdOne4t+26294zClbVm/b4PPsPf9M+IMAsRgy
 QTN1smgn6z/sDGlZX7wy7Hbx5yxhLABYYak1jHggKRCqEFUQqoBUYacpEjeACuqQqqEuAGpDI2
 eDSJ5qW1fg3QJmQakM6SY0bGSo/JUg/oCgtay+wxBQCLJGE2AGsQl1ErEGbLATI6iVDzUIFNA2
 EpkdmiISKwpaFVNNJQQNaBhf36JUTrNI6CpQSBLSbd+pMyUBlBDz71jx3+p6/X6A0AE+5ZiAwA
 A
X-Change-ID: 20261201-ksmbd-conn-state-rsp-372fd8567ae0
To: Namjae Jeon <linkinjeon@kernel.org>
Cc: ChenXiaoSong <chenxiaosong@chenxiaosong.com>, 
 Ian Bridges <icb@fastmail.org>, linux-cifs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Tom Talpey <tom@talpey.com>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798265415; l=22619;
 i=andreas@aclaesson.com; s=20261109; h=from:subject:message-id;
 bh=xD97TYq2sYhfvVhHT1uFS0SMlBkN8JUrTfucYXVURwY=;
 b=GsNlp1h0AToubTJ0R9niuV1akBcgVpqC1GsibmnkMwbHwuAkrlVxPfDcGorsckwPpx/md/bxY
 JIeZeN9umLlBl0nvq4zAupuYf3UMqPPxPwh2dNnkK7jKXBb40gBsNUv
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
signing or encryption, gets no response if it could not be verified.
That includes a signed or encrypted SESSION_SETUP, which has no session
at this point. If such a request was validated, its charge is taken off
the total, so that the total stays in step with the sequence window. A
later command of a compound is still answered: the previous response
already points to it.

If the server requires encryption and the connection negotiated it, a
request on a session that was not itself encrypted gets no response,
not even as a later command of a compound, because the response would
go out in plaintext.

A single CANCEL gets no response, as in smb2_cancel().

Move the handling of the last response of a compound out of
is_chained_smb2_message() into smb2_end_compound_rsp(), so that it can
be used here before signing.

Fixes: e2b76ab8b5c9 ("ksmbd: add support for read compound")
Signed-off-by: Andreas Claesson <andreas@aclaesson.com>
---
Found with syzkaller, using local descriptions for ksmbd. The analysis,
the patch and the tests were done with the assistance of an LLM (Claude).

Tested on ksmbd-for-next (d22e11cbcd39) in QEMU with KASAN, with the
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
- unsigned ECHO on a session that requires signing and has encryption
  negotiated: no response
- signed ECHO on that session: signed, the signature verifies
- encrypted ECHO on that session: encrypted, 64 credits
- signed SESSION_SETUP: no response
- encrypted SESSION_SETUP: no response

With "smb3 encryption = mandatory", on the same kernels:

- single signed ECHO: no response (v8 answered it signed, in plaintext)
- single unsigned ECHO: no response
- single encrypted ECHO: encrypted, 64 credits
- the signed compound from the commit message, with a NEGOTIATE or an
  ECHO after the LOCK, also with a wrong signature: no response to the
  compound (v8 sent the LOCK response and a plaintext
  STATUS_CONNECTION_DISCONNECTED response)
- encrypted compound with an ECHO: both responses are encrypted, 128
  credits

With "smb3 encryption = mandatory" and a client that does not offer
encryption, which ksmbd still serves in plaintext, the single signed
and unsigned ECHO and the signed compounds above get the same
responses as without that setting.

A single CANCEL only gets here if the state changes after
smb2_check_user_session() has passed it, so it was tested with a kernel
that delays every CANCEL by 1.5 s at the start of __process_request()
(test only). An unsigned, a signed and an encrypted CANCEL: no response.
v7 answered all three.

A failure to pin the error response and a failure to set the credits
were forced with a test-only change. A single request then gets no
response. After a credit failure a later command of a compound is
answered unsigned, and after a pin failure the compound gets no
response. In all cases above, total_credits was equal to the number of
sequence numbers left in the window after the request, and
outstanding_credits was 0.

Not tested: a signed request on a session that is still in progress.

As in v4, a later command of a compound that cannot be verified is
still answered, unsigned.

Known and not changed here: a CANCEL that is processed after the
connection has left the good state is still answered, with
STATUS_USER_SESSION_DELETED, because smb2_check_user_session() rejects
it before __process_request() runs. Only a CANCEL that passed that
check before the state changed reaches the path changed here.
---
Changes in v11:
- Do not read sess->enc for the encryption check. v10 read it before
  the acquire of the session state, and a session that is
  reauthenticated is in progress again. Check instead that the server
  requires encryption, that the connection negotiated it and that the
  request was not encrypted (Sashiko).
- Rebase onto the current ksmbd-for-next and rerun the tests there.
- Link to v10: https://patch.msgid.link/20261225-ksmbd-conn-state-rsp-v10-1-51149676b7b7@aclaesson.com

Changes in v10:
- Drop the v9 change. sess->enc is set whenever encryption is
  negotiated, so v9 also left a signed request on a session that does
  not require encryption unverified: no response to a single one, and
  an unsigned response without consuming the MessageId in a compound
  (Sashiko).
- Instead, send no response to a request that was not encrypted when
  the server requires encryption, also for a later command of a
  compound, whose earlier responses are then dropped as well (Namjae,
  Sashiko).
- Link to v9: https://patch.msgid.link/20261223-ksmbd-conn-state-rsp-v9-1-002e0b57f128@aclaesson.com

Changes in v9:
- Do not validate a signed request on a session that has encryption
  negotiated. Its response would go out in plaintext, so a single one
  now gets no response and a later command of a compound gets the
  unsigned response (Namjae).
- Link to v8: https://patch.msgid.link/20261221-ksmbd-conn-state-rsp-v8-1-a9e23753d541@aclaesson.com

Changes in v8:
- Send no response to a single SMB2 CANCEL, as smb2_cancel() does
  (Namjae).
- Rebase onto the current ksmbd-for-next and rerun the tests there.
- Link to v7: https://patch.msgid.link/20261218-ksmbd-conn-state-rsp-v7-1-a1773b3e0479@aclaesson.com

Changes in v7:
- Send no response to a single unprotected request when the session
  requires signing and has encryption negotiated, or when the server
  requires encryption. Session setup clears sess->sign in that case, so
  v6 answered it unsigned. Use smb2_sess_needs_protection() for the
  check (Sashiko).
- Rebase onto the current ksmbd-for-next and rerun the tests there.
- Link to v6: https://patch.msgid.link/20261211-ksmbd-conn-state-rsp-v6-1-1d233072e8d1@aclaesson.com

Changes in v6:
- Stop counting the charge as outstanding under the same lock that
  takes it off total_credits. In v5 it stayed outstanding until the
  send path, so it was counted twice for a moment (Sashiko).
- Drop the Assisted-by tag (ChenXiaoSong).
- Rebase onto the current ksmbd-for-next and rerun the tests there.
- Link to v5: https://patch.msgid.link/20261208-ksmbd-conn-state-rsp-v5-1-4772b740f4c3@aclaesson.com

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
 fs/smb/server/server.c  | 143 ++++++++++++++++++++++++++++++++++++++++++++----
 fs/smb/server/smb2pdu.c |  47 ++++++++++------
 fs/smb/server/smb2pdu.h |   2 +
 3 files changed, 163 insertions(+), 29 deletions(-)

diff --git a/fs/smb/server/server.c b/fs/smb/server/server.c
index f1e15ce80346..7692403cb301 100644
--- a/fs/smb/server/server.c
+++ b/fs/smb/server/server.c
@@ -106,15 +106,8 @@ char *ksmbd_work_group(void)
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
@@ -177,6 +170,132 @@ static int ksmbd_set_failed_rsp_credits(struct ksmbd_work *work)
 	return 0;
 }
 
+/*
+ * A request that was validated has used its MessageId. If it is not
+ * answered through smb2_set_rsp_credits(), take its credits off the total
+ * here, so that the total stays in step with the sequence window. As there,
+ * the charge stops being outstanding under the same lock.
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
+	conn->outstanding_credits -= work->credit_charge;
+	work->credit_charge = 0;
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
+ * signing or encryption, gets no response if it could not be verified.
+ * This includes a SESSION_SETUP, which has no session here. A later
+ * command of a compound is still answered: the previous response already
+ * points to a next one, and dropping the message would also drop the
+ * responses to the commands before it.
+ *
+ * If the server requires encryption and the connection negotiated it, a
+ * request on a session that was not itself encrypted gets no response,
+ * also as a later command of a compound, as the response would go out in
+ * plaintext. This is fixed at NEGOTIATE, before there is a session, so it
+ * also holds while the session is being set up or reauthenticated. A
+ * connection that did not negotiate encryption is answered in plaintext,
+ * as elsewhere.
+ *
+ * A single SMB2 CANCEL gets no response, as in smb2_cancel(). It consumes
+ * no sequence number and no credit, so there is nothing to charge.
+ */
+static void ksmbd_conn_state_rsp(struct ksmbd_work *work)
+{
+	struct ksmbd_conn *conn = work->conn;
+	struct ksmbd_session *sess = work->sess;
+	bool signed_req = false, charged = false, verified = false;
+	struct smb2_hdr *hdr;
+
+	if (!work->next_smb2_rcv_hdr_off &&
+	    conn->ops->get_cmd_val(work) == SMB2_CANCEL_HE) {
+		work->send_no_response = 1;
+		return;
+	}
+
+	if (sess && !work->encrypted && smb3_encryption_negotiated(conn) &&
+	    (server_conf.flags & KSMBD_GLOBAL_FLAG_SMB2_ENCRYPTION)) {
+		work->send_no_response = 1;
+		return;
+	}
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
+	    (signed_req || work->encrypted ||
+	     (sess && smb2_sess_needs_protection(sess))))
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
 
@@ -188,8 +307,10 @@ static int __process_request(struct ksmbd_work *work, struct ksmbd_conn *conn,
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
index 45d480728775..fba0ff647667 100644
--- a/fs/smb/server/smb2pdu.c
+++ b/fs/smb/server/smb2pdu.c
@@ -717,6 +717,32 @@ static size_t smb2_min_rsp_size(const struct smb_version_values *vals, __le16 cm
 	return MAX_CIFS_SMALL_BUFFER_SIZE;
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
@@ -726,7 +752,7 @@ static size_t smb2_min_rsp_size(const struct smb_version_values *vals, __le16 cm
 bool is_chained_smb2_message(struct ksmbd_work *work)
 {
 	struct smb2_hdr *hdr = smb_get_msg(work->request_buf);
-	unsigned int len, next_cmd;
+	unsigned int next_cmd;
 
 	if (hdr->ProtocolId != SMB2_PROTO_NUMBER)
 		return false;
@@ -760,22 +786,7 @@ bool is_chained_smb2_message(struct ksmbd_work *work)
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
 
@@ -2745,7 +2756,7 @@ static bool smb2_check_sess_setup_sign_req(struct ksmbd_work *work,
  * negotiated encryption does not count: clients such as the Linux one always
  * offer it, and then legitimately send unsigned, unencrypted requests.
  */
-static bool smb2_sess_needs_protection(struct ksmbd_session *sess)
+bool smb2_sess_needs_protection(struct ksmbd_session *sess)
 {
 	if (sess->sign)
 		return true;
diff --git a/fs/smb/server/smb2pdu.h b/fs/smb/server/smb2pdu.h
index 3edd7747b96f..91d9dc0b6198 100644
--- a/fs/smb/server/smb2pdu.h
+++ b/fs/smb/server/smb2pdu.h
@@ -386,9 +386,11 @@ int init_smb2_rsp_hdr(struct ksmbd_work *work);
 bool smb2_check_compound_fid(struct ksmbd_work *work);
 int smb2_allocate_rsp_buf(struct ksmbd_work *work);
 bool is_chained_smb2_message(struct ksmbd_work *work);
+void smb2_end_compound_rsp(struct ksmbd_work *work);
 int init_smb2_neg_rsp(struct ksmbd_work *work);
 void smb2_set_err_rsp(struct ksmbd_work *work);
 int smb2_check_user_session(struct ksmbd_work *work);
+bool smb2_sess_needs_protection(struct ksmbd_session *sess);
 int smb2_get_ksmbd_tcon(struct ksmbd_work *work);
 bool smb2_is_sign_req(struct ksmbd_work *work, unsigned int command);
 int smb2_check_sign_req(struct ksmbd_work *work);

---
base-commit: d22e11cbcd39ef6febc060dd043a0c98518c5b65
change-id: 20261201-ksmbd-conn-state-rsp-372fd8567ae0

Best regards,
--  
Andreas Claesson <andreas@aclaesson.com>

