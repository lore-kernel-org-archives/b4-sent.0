From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 05 Dec 2026 09:59:57 +0000
Subject: [PATCH 6.18.y] smb: client: reject short or out-of-range FIND
 response parameters
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-smb-find-618b-v1-1-b8acf63d948a@certik.com>
X-B4-Tracking: v=1; b=H4sIAJzgE2sC/1WNzQ7CIBCEX6XZs1sLEay+ivHAz9ZiFBq2Gk3Td
 xf05HG+zHyzAFMOxHBsFsj0DBxSLEFsGnCjiRfC4EsG2UktZKeQ7xaHED1q0VvcS9XvDkaSIwV
 lM2UawuvrO4FuRd++4fzj/LBXcnOV1aY1TGiziW6siCn6OaUbVr79O4F1/QAaEgvKpwAAAA==
X-Change-ID: 20261205-smb-find-618b-725849a2ece5
In-Reply-To: <2026110410-hastily-acutely-1e29@gregkh>
References: <2026110410-hastily-acutely-1e29@gregkh>
To: stable@vger.kernel.org
Cc: diego@bynar.io, pc@manguebit.org, dhowells@redhat.com, 
 sfrench@samba.org, smfrench@gmail.com, ronniesahlberg@gmail.com, 
 sprasad@microsoft.com, tom@talpey.com, bharathsm@microsoft.com, 
 linux-cifs@vger.kernel.org, samba-technical@lists.samba.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796464796; l=8135;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Kgw0uBZvbl3aLFIshlFaoyFdL103/6oQS3SYjW78VdA=;
 b=qDdKs0LcD/tp5yrbjcpz0p+RuZUYtdsEuJAjlUzNwLlTX7aDUjzAHbgQp0KX+WRmdLcW84dih
 sJfSBpUD5XHB3EASW6a/kVJ6DGTFA4qLn53kmzVLGRci4bfxwNS45EZ
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Diego Oliva <diego@bynar.io>

commit 531aa4239b0d80d7146b102b98f7aa7da989ccdd upstream.

CIFSFindFirst() and CIFSFindNext() read the SearchHandle, SearchCount,
EndofSearch and LastNameOffset of a TRANS2_FIND_FIRST2 or
TRANS2_FIND_NEXT2 response at ParameterOffset. validate_t2() bounds
the offset at 1024 and ParameterCount below 512, and nothing compares
them with the number of bytes SendReceive() copied into the buffer or
with the size of the response parameters. smb_init() places the
request and the response in the same cifs_request allocation and
cifs_buf_get() clears only the start of it, so a short response with a
ParameterOffset past its end has the search handle, the entry count,
the end-of-search flag and the last-entry offset read out of the
request that was just sent, or out of whatever the allocation held
before, and a ParameterCount smaller than the parameters has them read
past the end of the parameter block. The reads stay inside the
allocation, but what they return is not part of the response, and
CIFSFindFirst() then hands back a search handle the server never sent.
That handle is sent back to the server in the next FIND_NEXT2 or
FIND_CLOSE2, so two bytes of the buffer leak at an offset the server
picks.

SMB1 is not negotiated by default; reaching this code requires an
explicit vers=1.0 mount.

Reject a response whose parameter area is smaller than the response
parameters or extends past the received length, returning smb_EIO2()
with a new smb_eio_traces value for each of the two responses, like
the other response checks this file gained since v6.19. Backports to
trees before v6.19 need smb_EIO2() replaced with -EINVAL and the
trace.h hunk dropped.

A conforming server is not affected. The parameter block of a
transaction response is part of the SMB, so ParameterOffset +
ParameterCount cannot exceed the smbCalcSize() bytes that
SendReceive() copies, and the response parameters are 10 bytes for
FIND_FIRST2 and 8 bytes for FIND_NEXT2, which is what
T2_FFIRST_RSP_PARMS and T2_FNEXT_RSP_PARMS hold.

This patch depends on "smb: client: reject FIND data areas that run
past the received response", whose declarations it extends.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org # 6.19.x
Assisted-by: Bynario AI
Signed-off-by: Diego Oliva <diego@bynar.io>
Reviewed-by: David Howells <dhowells@redhat.com>
Signed-off-by: Paulo Alcantara <pc@manguebit.org>
[ adapted to 6.18.y: CIFSFindFirst(), CIFSFindNext() locals and BCC bound ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.18.y's SendReceive() reports the RFC1002 payload length rather than
the BCC-derived SMB size, and the transport accepts padding past the
logical message, so both checks bound the parameter area by the smaller
of bytes_returned and smbCalcSize(). Upstream compares against
bytes_returned alone. The data-area guard this depends on, smb_EIO2()
and the trace enum are already in 6.18.y.

Tested on v6.18.66: W=1 allmodconfig builds of cifssmb.o and trace.o
with no new warnings, and a patched kernel boots with CIFS and SMB1
registered. The rejection paths were checked in source, not exercised
against a server.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 fs/smb/client/cifssmb.c | 40 ++++++++++++++++++++++++++++++++++------
 fs/smb/client/trace.h   |  2 ++
 2 files changed, 36 insertions(+), 6 deletions(-)

diff --git a/fs/smb/client/cifssmb.c b/fs/smb/client/cifssmb.c
index 320274e7f705..b401f84a0ac6 100644
--- a/fs/smb/client/cifssmb.c
+++ b/fs/smb/client/cifssmb.c
@@ -4323,9 +4323,10 @@ CIFSFindFirst(const unsigned int xid, struct cifs_tcon *tcon,
 	      struct cifs_search_info *psrch_inf, bool msearch)
 {
 /* level 257 SMB_ */
+	unsigned int parm_off, parm_count, data_off, data_count;
+	unsigned int rsp_len;
 	TRANSACTION2_FFIRST_REQ *pSMB = NULL;
 	TRANSACTION2_FFIRST_RSP *pSMBr = NULL;
-	unsigned int data_off, data_count;
 	struct nls_table *nls_codepage;
 	T2_FFIRST_RSP_PARMS *parms;
 	unsigned int lnoff;
@@ -4446,6 +4447,20 @@ CIFSFindFirst(const unsigned int xid, struct cifs_tcon *tcon,
 		return rc;
 	}
 
+	rsp_len = min_t(unsigned int, bytes_returned,
+			smbCalcSize(&pSMBr->hdr) - offsetof(struct smb_hdr, Protocol));
+	parm_off = le16_to_cpu(pSMBr->t2.ParameterOffset);
+	parm_count = le16_to_cpu(pSMBr->t2.ParameterCount);
+	if (parm_count < sizeof(*parms) ||
+	    parm_off + parm_count > rsp_len) {
+		cifs_dbg(FYI, "%s: bad parameter area offset %u count %u for response of %u\n",
+			 __func__, parm_off, parm_count, rsp_len);
+		rc = smb_EIO2(smb_eio_trace_ffirst_param_area,
+			      parm_off, parm_count);
+		cifs_buf_release(pSMB);
+		return rc;
+	}
+
 	data_off = le16_to_cpu(pSMBr->t2.DataOffset);
 	data_count = le16_to_cpu(pSMBr->t2.DataCount);
 	if (data_off + data_count > (unsigned int)bytes_returned) {
@@ -4460,8 +4475,7 @@ CIFSFindFirst(const unsigned int xid, struct cifs_tcon *tcon,
 	psrch_inf->smallBuf = false;
 	psrch_inf->srch_entries_start = (char *)&pSMBr->hdr.Protocol + data_off;
 
-	parms = (T2_FFIRST_RSP_PARMS *)((char *)&pSMBr->hdr.Protocol +
-					le16_to_cpu(pSMBr->t2.ParameterOffset));
+	parms = (T2_FFIRST_RSP_PARMS *)((char *)&pSMBr->hdr.Protocol + parm_off);
 	psrch_inf->endOfSearch = !!parms->EndofSearch;
 
 	psrch_inf->entries_in_buffer = le16_to_cpu(parms->SearchCount);
@@ -4489,9 +4503,10 @@ int CIFSFindNext(const unsigned int xid, struct cifs_tcon *tcon,
 		 __u16 searchHandle, __u16 search_flags,
 		 struct cifs_search_info *psrch_inf)
 {
+	unsigned int parm_off, parm_count, data_off, data_count;
+	unsigned int rsp_len;
 	TRANSACTION2_FNEXT_REQ *pSMB = NULL;
 	TRANSACTION2_FNEXT_RSP *pSMBr = NULL;
-	unsigned int data_off, data_count;
 	unsigned int name_len;
 	T2_FNEXT_RSP_PARMS *parms;
 	unsigned int lnoff;
@@ -4577,6 +4592,20 @@ int CIFSFindNext(const unsigned int xid, struct cifs_tcon *tcon,
 		return rc;
 	}
 
+	rsp_len = min_t(unsigned int, bytes_returned,
+			smbCalcSize(&pSMBr->hdr) - offsetof(struct smb_hdr, Protocol));
+	parm_off = le16_to_cpu(pSMBr->t2.ParameterOffset);
+	parm_count = le16_to_cpu(pSMBr->t2.ParameterCount);
+	if (parm_count < sizeof(*parms) ||
+	    parm_off + parm_count > rsp_len) {
+		cifs_dbg(FYI, "%s: bad parameter area offset %u count %u for response of %u\n",
+			 __func__, parm_off, parm_count, rsp_len);
+		rc = smb_EIO2(smb_eio_trace_fnext_param_area,
+			      parm_off, parm_count);
+		cifs_buf_release(pSMB);
+		return rc;
+	}
+
 	data_off = le16_to_cpu(pSMBr->t2.DataOffset);
 	data_count = le16_to_cpu(pSMBr->t2.DataCount);
 	if (data_off + data_count > (unsigned int)bytes_returned) {
@@ -4588,8 +4617,7 @@ int CIFSFindNext(const unsigned int xid, struct cifs_tcon *tcon,
 
 	/* BB fixme add lock for file (srch_info) struct here */
 	psrch_inf->unicode = !!(pSMBr->hdr.Flags2 & SMBFLG2_UNICODE);
-	response_data = (char *)&pSMBr->hdr.Protocol +
-		le16_to_cpu(pSMBr->t2.ParameterOffset);
+	response_data = (char *)&pSMBr->hdr.Protocol + parm_off;
 	parms = (T2_FNEXT_RSP_PARMS *)response_data;
 	response_data = (char *)&pSMBr->hdr.Protocol + data_off;
 
diff --git a/fs/smb/client/trace.h b/fs/smb/client/trace.h
index 670612d1a449..00513c6fd92b 100644
--- a/fs/smb/client/trace.h
+++ b/fs/smb/client/trace.h
@@ -30,6 +30,8 @@
 	EM(smb_eio_trace_ea_next_offset,		"ea_next_offset") \
 	EM(smb_eio_trace_ea_overrun,			"ea_overrun") \
 	EM(smb_eio_trace_extract_will_pin,		"extract_will_pin") \
+	EM(smb_eio_trace_ffirst_param_area,		"ffirst_param_area") \
+	EM(smb_eio_trace_fnext_param_area,		"fnext_param_area") \
 	EM(smb_eio_trace_forced_shutdown,		"forced_shutdown") \
 	EM(smb_eio_trace_getacl_bcc_too_small,		"getacl_bcc_too_small") \
 	EM(smb_eio_trace_getcifsacl_param_count,	"getcifsacl_param_count") \

---
base-commit: 2c7bb1d0212c23234a9f85123eb7a36eecc76776
change-id: 20261205-smb-find-618b-725849a2ece5

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

