From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 01:03:24 +0100
Subject: [PATCH] boot: pxe_utils: fail when the append line is truncated
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-pxe-append-size-v1-1-82a2df1fa5ac@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTsJLQ1Br2JcQPsDw6I2HTUEw
 t2puvwW7+2kyAKlW7VTxkdUnrHAXCrycx8nsIRisrVtjTWOB8dpBfcpIQZW2cDXbmwb3zkfXEM
 lTBmjrL/p/fG3vocF/vU90XGcGFxcAXYAAAA=
X-Change-ID: 20261214-b4-pxe-append-size-98f63c84cd43
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, Simon Glass <sjg@chromium.org>, 
 Mattijs Korpershoek <mkorpershoek@kernel.org>, Petr Pavlata <petr@acrux.cz>, 
 David Heidelberg <david@ixit.cz>, Alexey Charkov <alchark@flipper.net>, 
 Suraj Kakade <suraj.hanumantkakade@amd.com>, 
 Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797293010; l=1896;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=HnRpbI90Tn/pmoUaD43PW4gzMZ4oj/qJ9DdI3gKOpbI=;
 b=5Vd7ByN2yf1yGNatBV4Iq6GC4Xnwa5lWyov6EDonNSUlH6MR5Q3ppsZshIAvjnzTduyQyO/J6
 r/C0TjkVfKjD5yo/0HSW/G09rwhOTIZYWMT5l61C7fWCp3aAvGhYMLV
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cli_simple_process_macros() reports -ENOSPC when the expansion does not fit
the buffer.

Check the result and refuse to boot the label instead.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
label_boot() and label_localboot() ignore the -ENOSPC from
cli_simple_process_macros(). Therefore an append line which is too long
once its variables are expanded is booted truncated.

Check the result and refuse to boot the label instead.
---
 boot/pxe_utils.c | 16 ++++++++++++----
 1 file changed, 12 insertions(+), 4 deletions(-)

diff --git a/boot/pxe_utils.c b/boot/pxe_utils.c
index 8ec48a43bfa..10c1f273f55 100644
--- a/boot/pxe_utils.c
+++ b/boot/pxe_utils.c
@@ -283,8 +283,12 @@ static int label_localboot(struct pxe_label *label)
 	if (label->append) {
 		char bootargs[CONFIG_SYS_CBSIZE];
 
-		cli_simple_process_macros(label->append, bootargs,
-					  sizeof(bootargs));
+		if (cli_simple_process_macros(label->append, bootargs,
+					      sizeof(bootargs))) {
+			printf("append overflow, expanded to more than %zd\n",
+			       sizeof(bootargs));
+			return -ENOSPC;
+		}
 		env_set("bootargs", bootargs);
 	}
 
@@ -632,8 +636,12 @@ int label_boot(struct pxe_context *ctx, struct pxe_label *label)
 		strcat(bootargs, ip_str);
 		strcat(bootargs, mac_str);
 
-		cli_simple_process_macros(bootargs, finalbootargs,
-					  sizeof(finalbootargs));
+		if (cli_simple_process_macros(bootargs, finalbootargs,
+					      sizeof(finalbootargs))) {
+			printf("bootarg overflow, expanded to more than %zd\n",
+			       sizeof(finalbootargs));
+			goto cleanup;
+		}
 		env_set("bootargs", finalbootargs);
 		printf("append: %s\n", finalbootargs);
 	}

---
base-commit: 673981ba9307e7b48ff1ee7882535c1cc86cf49a
change-id: 20261214-b4-pxe-append-size-98f63c84cd43

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

