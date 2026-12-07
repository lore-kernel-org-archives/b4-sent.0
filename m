From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 07 Dec 2026 14:29:25 -0600
Subject: [PATCH] MIPS: alchemy: Fix double free on devboard device
 registration failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l922-v1-1-bf12914249b2@gmail.com>
X-B4-Tracking: v=1; b=H4sIACQXF2sC/yXM0QpAQBBA0V/RPNsao4hfkQe7ZhmEdpGSf7d4P
 HW7F3h2wh7K6ALHh3hZ5oAkjsD0zdyxkjYYCClLCHM16r1TU0GkqEBEa9PcUAahXx1bOb9XVf/
 2ux7YbO8A7vsB8yw17m0AAAA=
X-Change-ID: 20261207-kbug-l922-29000ff37c26
To: Thomas Bogendoerfer <tsbogend@alpha.franken.de>
Cc: Manuel Lauss <manuel.lauss@googlemail.com>, linux-mips@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796675364; l=1773;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=jIzN4IzMqThlB0EcK9aKcOoBaWLGsVT4X+yqopomSC4=;
 b=r4vhNnfeuKAWpnD29yLuzF9avPGGd5iI6FJNf67LW7SWckulX20pV0rI23EXiXka/QTzMBk3F
 fyP9i32SQGdAKOE4R9YbuoTq79GYaneWrCUG7t6zUUuPUnu3LCPciPr
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When platform_device_add() fails, db1x_register_pcmcia_socket() and
db1x_register_norflash() call platform_device_put(), whose release
callback frees the resource array and platform data attached to the
device, and then fall through to kfree() the same buffers again.

Skip the frees of what the device now owns. In
db1x_register_norflash() still free the partition array.

Found by a static analysis tool.

Fixes: 27dd65ac9afa ("MIPS: Alchemy: devboards: wire up new PCMCIA driver.")
Fixes: 206aa6cdadad ("MIPS: Alchemy: physmap-flash for all devboards")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Not compiled: arch/mips/alchemy/devboards/platform.c (mips code,
  cannot be built on x86).
- checkpatch.pl --strict: no errors or warnings.
---
 arch/mips/alchemy/devboards/platform.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/arch/mips/alchemy/devboards/platform.c b/arch/mips/alchemy/devboards/platform.c
index fbc93d729c50..a91195b0ed63 100644
--- a/arch/mips/alchemy/devboards/platform.c
+++ b/arch/mips/alchemy/devboards/platform.c
@@ -143,6 +143,8 @@ int __init db1x_register_pcmcia_socket(phys_addr_t pcmcia_attr_start,
 		return 0;
 
 	platform_device_put(pd);
+	return ret;
+
 out:
 	kfree(sr);
 	return ret;
@@ -239,6 +241,8 @@ int __init db1x_register_norflash(unsigned long size, int width,
 		return ret;
 
 	platform_device_put(pd);
+	goto out1;
+
 out3:
 	kfree(pfd);
 out2:

---
base-commit: aebb7274476403040d582c61478df8f4a7bf9cd3
change-id: 20261207-kbug-l922-29000ff37c26

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

