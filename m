From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 24 Dec 2026 13:11:23 +0000
Subject: [PATCH vulns] CVE-2026-157638: add write-up reference
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-cve-2026-157638-ref-v1-1-684d7c372dcc@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6W8swtNatrgr4iHmKy6IlGyNgil/
 26qxxmYWaBchBWHbkHhKirP3MDsOsRbyFcmSY1hezsaa/cUK9MGZNw0Dp4KX8ilkCbf+zAEh1a
 +mpTP73pEnR9Zcfprnc93ju/tiHX9Ak7Y909+AAAA
X-Change-ID: 20261224-cve-2026-157638-ref-5dad7808a3a5
To: cve@kernel.org
Cc: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 linux-kernel@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798117884; l=940;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=c63nvpTpRr7EzWtroyAEg7ga2PDvgpwFaKVfrmRptxQ=;
 b=JDqRsUV6ta/5Vbz3Q9tPDqZtU0uJMylss+bCYQyRIlRuOUlnOQyvwoE4bQAKkiC9yCi+gW8In
 om+d7TJ/La+DbnGL2xv4H/8e6ts53EWvSla60b4FzNYhZvutUHmmnnj
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the technical write-up by the reporter and author of the fix. It
covers the cause, lab measurements, fixed versions and mitigations.

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
I found this issue and wrote the fix. This adds only the .reference file, on
the assumption that the .json and .mbox are regenerated on your side.
---
 cve/published/2026/CVE-2026-157638.reference | 1 +
 1 file changed, 1 insertion(+)

diff --git a/cve/published/2026/CVE-2026-157638.reference b/cve/published/2026/CVE-2026-157638.reference
new file mode 100644
index 000000000..a884cbc2e
--- /dev/null
+++ b/cve/published/2026/CVE-2026-157638.reference
@@ -0,0 +1 @@
+https://blog.jamessawyer.co.uk/2026/linux-router-forged-icmp-pmtu-forwarding/

---
base-commit: 88d445ca5b66e92415990a560b1b460677472503
change-id: 20261224-cve-2026-157638-ref-5dad7808a3a5

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

