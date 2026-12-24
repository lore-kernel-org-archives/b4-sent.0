From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 24 Dec 2026 13:05:44 +0000
Subject: [PATCH v4] scsi: target: iscsi: only reuse the waiting Text
 command for a continuation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-iscsi-text-double-listadd-v4-1-44dd6962588f@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42Oyw6CMBBFf8V0bU0fWsSV/2FclM5U6gNMB1BC+
 HcLbjVheTL3njsDI4wBiR1WA4vYBQp1lWC7XjFX2uqCPEBipoQyUgnNAzkKvMF3w6Fuizvye6D
 GAvB0FZCLfZbvDUv9Z0Qf3rP7dP4ytcUVXTMJp0SZmnXs5/FOTrklO53kkoP3uTFWCufF8WofS
 GRfPcaNqzftjU17nVpsVMmoDRaI2dbsMvhn1IuNOhmzHYBGnzvUP38cx/EDmn1dfoABAAA=
X-Change-ID: 20261203-iscsi-text-double-listadd-2030d9087986
To: "Martin K. Petersen" <mkp@kernel.org>
Cc: linux-scsi@vger.kernel.org, target-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Leon Romanovsky <leon@kernel.org>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Sagi Grimberg <sagi@grimberg.me>, 
 linux-rdma@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798117546; l=8760;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=ZqORoUyhbS9TT1YyUFhnxszxy34Ad+SD/xKnx4uyW7Q=;
 b=o88v3GxC5rNzJM81NYaUsTHoZCrUyVL0jZCtfcSN1hDu3DLYHwGEpVwcshj9njtEZnd82R9Bs
 WLd7e0kX9d6Dx81TwfG42pgBEFkuOPP8hA29Um1oyocns3zrJ2FKuuV
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A Text Request with TTT != 0xFFFFFFFF asks for the next part of a
SendTargets response that the target split across PDUs. iscsi_target,
isert and cxgbit look the command up with iscsit_find_cmd_from_itt(),
which returns any command on conn_cmd_list with that ITT: SCSI, TMR,
NOP-Out or Text, in any state. The Text path then rewrites it into a
Text command in iscsit_setup_text_cmd() and takes the TTT from the
initiator's header in iscsit_process_text_cmd(), without comparing it
with the TTT the target issued.

Several things go wrong on the looked-up command, which is still linked
on conn_cmd_list:

- A continuation that carries a "SendTargets=" payload runs a new request
  on it and list_add_tail()s it onto conn_cmd_list a second time.
- The rejects in iscsit_setup_text_cmd() (payload too long, F bit clear
  or C bit set) call iscsit_reject_cmd() on it, which overwrites
  cmd->buf_ptr, queues a second response, re-adds it to conn_cmd_list
  and, for a SCSI command, drops a se_cmd reference the reject does not
  own.
- A continuation carrying the ITT of a pending NOP-Out or SCSI command
  turns that command into a Text command.

A Text command stays on conn_cmd_list until the initiator's ExpStatSN
acknowledges it, and discovery sessions accept Text Requests without
authentication by default (iscsit_load_discovery_tpg()).

Add iscsit_find_text_cmd(), used by all three transports, which returns
only a Text command with the same ITT whose targ_xfer_tag is the TTT in
the header, and only for an empty, final continuation. Anything else is
handled as an unknown ITT is today: iscsi_target and cxgbit send a
Reject through iscsit_add_reject() and close the connection, and isert
drops the PDU. With that, the rejects in iscsit_setup_text_cmd() are
never reached for a looked-up command.

Tested on v7.4-rc1 (x86_64, CONFIG_DEBUG_LIST=y) in virtme-ng, with a raw
iSCSI client against an rd_mcp LUN on 127.0.0.1. Before this patch, a
continuation carrying 16 bytes of data on an unauthenticated discovery
session gives "list_add double add" from iscsit_process_text_cmd(); a
continuation with a TTT the target never issued is answered; and on a
normal session a continuation with the ITT of a pending NOP-Out is
answered with SendTargets data under that ITT. With this patch all three
are rejected and the connection is closed, a continuation with the ITT
of an in-flight WRITE is still rejected, and a correct continuation still
returns the next part. W=1 builds of iscsi_target.o, iscsi_target_util.o,
ib_isert.o and cxgbit_target.o are clean; isert and cxgbit were built but
not run.

The problem was found with an AI coding assistant (Claude, Anthropic)
during a source review, and Sashiko's review of v3 found the cross-command
cases. The assistant also wrote the patch and this changelog and ran the
tests above. I have reviewed all of it.

Fixes: e4f4e8016e68 ("iscsi/iser-target: Support multi-sequence sendtargets text response")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Changes in v4:
- Validate the command found for a continuation instead of rejecting
  through it (Sashiko's review of v3): new iscsit_find_text_cmd() returns
  only a Text command with the same ITT and the TTT the target issued,
  and only for an empty, final continuation. Used by iscsi_target, isert
  and cxgbit.
- Anything else is handled as an unknown ITT: iscsi_target and cxgbit
  reject through the connection and close it, isert drops the PDU. No
  reject ever runs on a looked-up command, and no unread payload is
  left in the stream.
- Reproduced on v7.4-rc1 and tested with the patch (see the commit message).
- Drop security@kernel.org from Cc: the analysis is public on lore.
- Disclose AI assistance in the changelog.
- Link to v3: https://patch.msgid.link/20261203-iscsi-text-double-listadd-v3-1-75dd3ef9ce30@jamessawyer.co.uk
---
 drivers/infiniband/ulp/isert/ib_isert.c     |  3 ++-
 drivers/target/iscsi/cxgbit/cxgbit_target.c |  3 ++-
 drivers/target/iscsi/iscsi_target.c         |  3 ++-
 drivers/target/iscsi/iscsi_target_util.c    | 39 +++++++++++++++++++++++++++++
 include/target/iscsi/iscsi_transport.h      |  2 ++
 5 files changed, 47 insertions(+), 3 deletions(-)

diff --git a/drivers/infiniband/ulp/isert/ib_isert.c b/drivers/infiniband/ulp/isert/ib_isert.c
index efa8d7b7844c..4ba4f260eb73 100644
--- a/drivers/infiniband/ulp/isert/ib_isert.c
+++ b/drivers/infiniband/ulp/isert/ib_isert.c
@@ -1287,7 +1287,8 @@ isert_rx_opcode(struct isert_conn *isert_conn, struct iser_rx_desc *rx_desc,
 		break;
 	case ISCSI_OP_TEXT:
 		if (be32_to_cpu(hdr->ttt) != 0xFFFFFFFF)
-			cmd = iscsit_find_cmd_from_itt(conn, hdr->itt);
+			cmd = iscsit_find_text_cmd(conn,
+						   (struct iscsi_text *)hdr);
 		else
 			cmd = isert_allocate_cmd(conn, rx_desc);
 
diff --git a/drivers/target/iscsi/cxgbit/cxgbit_target.c b/drivers/target/iscsi/cxgbit/cxgbit_target.c
index 3698f2eb097e..fea39ea3784c 100644
--- a/drivers/target/iscsi/cxgbit/cxgbit_target.c
+++ b/drivers/target/iscsi/cxgbit/cxgbit_target.c
@@ -1244,7 +1244,8 @@ static int cxgbit_target_rx_opcode(struct cxgbit_sock *csk)
 		break;
 	case ISCSI_OP_TEXT:
 		if (hdr->ttt != cpu_to_be32(0xFFFFFFFF)) {
-			cmd = iscsit_find_cmd_from_itt(conn, hdr->itt);
+			cmd = iscsit_find_text_cmd(conn,
+						   (struct iscsi_text *)hdr);
 			if (!cmd)
 				goto reject;
 		} else {
diff --git a/drivers/target/iscsi/iscsi_target.c b/drivers/target/iscsi/iscsi_target.c
index 124ff269b8e7..6d1c2ba2f36b 100644
--- a/drivers/target/iscsi/iscsi_target.c
+++ b/drivers/target/iscsi/iscsi_target.c
@@ -3971,7 +3971,8 @@ static int iscsi_target_rx_opcode(struct iscsit_conn *conn, unsigned char *buf)
 		break;
 	case ISCSI_OP_TEXT:
 		if (hdr->ttt != cpu_to_be32(0xFFFFFFFF)) {
-			cmd = iscsit_find_cmd_from_itt(conn, hdr->itt);
+			cmd = iscsit_find_text_cmd(conn,
+						   (struct iscsi_text *)hdr);
 			if (!cmd)
 				goto reject;
 		} else {
diff --git a/drivers/target/iscsi/iscsi_target_util.c b/drivers/target/iscsi/iscsi_target_util.c
index c1888c42afdd..e798535088a1 100644
--- a/drivers/target/iscsi/iscsi_target_util.c
+++ b/drivers/target/iscsi/iscsi_target_util.c
@@ -354,6 +354,45 @@ struct iscsit_cmd *iscsit_find_cmd_from_itt(
 }
 EXPORT_SYMBOL(iscsit_find_cmd_from_itt);
 
+/*
+ * A Text Request with a TTT other than 0xFFFFFFFF asks for the next part of
+ * a SendTargets response that the target split across PDUs. Return the Text
+ * command that is waiting for exactly that continuation: same ITT, and the
+ * TTT the target put in its last response. The caller reuses that command,
+ * which is still linked on conn_cmd_list, so any other command with the same
+ * ITT must not be returned, and the continuation must be an empty, final
+ * PDU: a payload would start a new request on the linked command.
+ */
+struct iscsit_cmd *iscsit_find_text_cmd(struct iscsit_conn *conn,
+					struct iscsi_text *hdr)
+{
+	struct iscsit_cmd *cmd;
+	u32 ttt = be32_to_cpu(hdr->ttt);
+
+	if (ntoh24(hdr->dlength) || !(hdr->flags & ISCSI_FLAG_CMD_FINAL) ||
+	    (hdr->flags & ISCSI_FLAG_TEXT_CONTINUE)) {
+		pr_err("Text continuation with data or without the F bit, ITT: 0x%08x TTT: 0x%08x\n",
+		       hdr->itt, ttt);
+		return NULL;
+	}
+
+	spin_lock_bh(&conn->cmd_lock);
+	list_for_each_entry(cmd, &conn->conn_cmd_list, i_conn_node) {
+		if (cmd->init_task_tag == hdr->itt &&
+		    cmd->iscsi_opcode == ISCSI_OP_TEXT &&
+		    cmd->targ_xfer_tag == ttt) {
+			spin_unlock_bh(&conn->cmd_lock);
+			return cmd;
+		}
+	}
+	spin_unlock_bh(&conn->cmd_lock);
+
+	pr_err("No Text command waiting for ITT: 0x%08x TTT: 0x%08x on CID: %u\n",
+	       hdr->itt, ttt, conn->cid);
+	return NULL;
+}
+EXPORT_SYMBOL(iscsit_find_text_cmd);
+
 struct iscsit_cmd *iscsit_find_cmd_from_itt_or_dump(
 	struct iscsit_conn *conn,
 	itt_t init_task_tag,
diff --git a/include/target/iscsi/iscsi_transport.h b/include/target/iscsi/iscsi_transport.h
index 42cfe02ea909..14a22342277a 100644
--- a/include/target/iscsi/iscsi_transport.h
+++ b/include/target/iscsi/iscsi_transport.h
@@ -133,6 +133,8 @@ extern void iscsit_add_cmd_to_immediate_queue(struct iscsit_cmd *,
 extern struct iscsit_cmd *
 iscsit_find_cmd_from_itt_or_dump(struct iscsit_conn *conn,
 				 itt_t init_task_tag, u32 length);
+struct iscsit_cmd *iscsit_find_text_cmd(struct iscsit_conn *conn,
+					struct iscsi_text *hdr);
 
 /*
  * From iscsi_target_nego.c

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261203-iscsi-text-double-listadd-2030d9087986

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

