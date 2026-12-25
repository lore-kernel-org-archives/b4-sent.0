From: Petr Hodina <petr.hodina@protonmail.com>
Date: Fri, 25 Dec 2026 11:07:16 +0100
Subject: [PATCH] efi_loader: find the vidconsole anywhere in stdout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-efi-console-vidconsole-v1-1-415d93f29475@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWMQQqDQAxFryJZO6ABDe1VShc6E9tImSkTFUG8u
 7HS3X/w/ttAOQsr3IsNMi+ikqJBXRbg3118sZNgDFhhWyM2jgdxPkVNH3aLhP8MRHQzg6hBsPM
 3m7j+wo/nxTr3I/vprMG+H/cTTvh6AAAA
X-Change-ID: 20261225-efi-console-vidconsole-d77796127752
To: u-boot@lists.u-boot-project.org, u-boot@lists.denx.de
Cc: Heinrich Schuchardt <xypron.glpk@gmx.de>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Tom Rini <trini@konsulko.com>, 
 Gregor Herburger <gregor.herburger@linutronix.de>, 
 Michal Simek <michal.simek@amd.com>, David Heidelberg <david@ixit.cz>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798193255; l=1704;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=lyoTihzh0En5h4hLnvsiJNEZHFq+E9190K+vCb9UtlM=;
 b=2EQ69qU0f/2xdnuLVThrIVvoGO8lWrC7EgLMXcNuOZPPwCEduP1j+Ngn+s1UFG8syjzcg+sqL
 AI7EsewExPPCx6+RphGPGwd89zYZVnNi7IIphe4y+LHJusFOq/qVMY3
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Match "vidconsole" anywhere in the list so the mode follows the screen
as it already does with stdout=vidconsole alone.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
On phones stdout is usually serial,vidconsole but the serial port is
rarely connected and the screen is the console that gets used.

The EFI console size query only recognised stdout starting with "vidconsole" so
it fell back to serial and left the text mode at 80x25 on a large display.

For example BengalOS (https://bengalos.phosh.mobi/) boots systemd-boot through
EFI and its boot entries are shown misaligned.

A similar change was posted before together with taking the smaller of
the two sizes but did not get merged:
https://patchwork.ozlabs.org/project/uboot/patch/20210804102217.2419510-2-art@khadas.com/
---
 lib/efi_loader/efi_console.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/lib/efi_loader/efi_console.c b/lib/efi_loader/efi_console.c
index 8d076058280..b4bfe737e54 100644
--- a/lib/efi_loader/efi_console.c
+++ b/lib/efi_loader/efi_console.c
@@ -344,7 +344,8 @@ static int __maybe_unused query_vidconsole(int *rows, int *cols)
 	struct udevice *dev;
 	struct vidconsole_priv *priv;
 
-	if (!stdout_name || strncmp(stdout_name, "vidconsole", 10))
+	/* stdout may list several devices ("serial,vidconsole,usbacm") */
+	if (!stdout_name || !strstr(stdout_name, "vidconsole"))
 		return -ENODEV;
 	stdout_dev = stdio_get_by_name("vidconsole");
 	if (!stdout_dev)

---
base-commit: ece349ade2973e220f524ce59e59711cc919263f
change-id: 20261225-efi-console-vidconsole-d77796127752

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

