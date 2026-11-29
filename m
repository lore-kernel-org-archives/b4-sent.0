From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sun, 29 Nov 2026 09:08:22 -0800
Subject: [PATCH] ARM: tegra: warmboot: encrypt the header fields and the
 copied code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-tegra-warmboot-encrypt-v1-1-972cd7fcf791@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrDtgIhTTq5QuknTUEUxkEn+Ke
 Pemdfkt3jsgkTAleFQHCK2cOIYCdavADzb0hPwuBl3ru1LaYKZeLG5WJhdjRgpePnNG7xrTttr
 VqjNQ4lmo4/0/fr4up8WN5PPvBuf5Bf+jtst6AAAA
X-Change-ID: 20261129-tegra-warmboot-encrypt-cb39882b01f9
To: Ion Agorria <ion@agorria.com>, u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thierry Reding <treding@nvidia.com>, Svyatoslav Ryhel <clamor95@gmail.com>, 
 Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3502;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=cENW+omC2Uij1/6mJLjb8Opa4nBulvYreCZazbp3eIQ=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNk8Mezp27/x96T+DedTLAl26Yuw3tL/6GdYecskvqALv
 sZVbQIdpSwMYlwMsmKKLKwNhqnzT7AFFOrPOwQzh5UJZAgDF6cATMR/MsM/O1ctt9w1X/MXthhp
 nmCNLl7HaXKMq+UJK2+sqryWPcNxRoYmnaK87WGHphX8uWOxs3biD68k+7CfxT9Yo+d9idWuSmA
 GAA==
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On ODM production secure devices, the encrypted warm boot image built
by warmboot_prepare_code() is corrupt, and the boot ROM rejects it.

encrypt_wb_code() expects its source to have the same layout as the
image, a header followed by the code, and skips the first 0x20 bytes
(up to random_aes_block) of both. But it is called with wb_start, the
bare code without a header, as the source. As a result, the header
fields after random_aes_block (length_secure, destination, entry_point,
code_length) hold code bytes 0x20-0x3f instead, the first 0x40 bytes of
the code are missing from the image, and 0x40 bytes past the end of the
code are read. The boot ROM decrypts the image, finds invalid header
fields and rejects it.

Fix this the way the unencrypted case already works: copy the code
behind the header first, then encrypt the header and the code in place.
Also stop on an encryption error instead of signing a partly written
image.

Tested on a Tegra30 device (Microsoft Surface RT, ODM production secure)
with a port of this code, by decrypting the generated image with the
device's SBK. Before this change, the destination and entry_point fields
held code bytes. After it, the header is as expected (destination =
entry_point = NV_WB_RUN_ADDRESS, correct lengths), the CMAC is valid and
the code is intact. LP0 resume itself could not be tested on that
device, which fails later for unrelated reasons. Build-tested for
seaboard.

Fixes: f230bc6cf7b1 ("ARM: tegra: Add LP0 support for ODM production")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
I found this while porting the Tegra20 warm boot code to Tegra30 for the
Microsoft Surface RT. The bug is in the shared Tegra20 code, so I'm sending
the fix on its own.

The problem was investigated, and this change and its description written,
with the help of an AI coding assistant; I reviewed the change and
checked it on my device as described above.
---
 arch/arm/mach-tegra/tegra20/warmboot.c | 20 ++++++++++++++------
 1 file changed, 14 insertions(+), 6 deletions(-)

diff --git a/arch/arm/mach-tegra/tegra20/warmboot.c b/arch/arm/mach-tegra/tegra20/warmboot.c
index 3fd39fe3c..153d74e03 100644
--- a/arch/arm/mach-tegra/tegra20/warmboot.c
+++ b/arch/arm/mach-tegra/tegra20/warmboot.c
@@ -284,12 +284,20 @@ int warmboot_prepare_code(u32 seg_address, u32 seg_length)
 	dst_header->entry_point = NV_WB_RUN_ADDRESS;
 	dst_header->code_length = length;
 
-	if (is_encrypted)
-		encrypt_wb_code((u8 *)wb_start, (u8 *)dst_header,
-				length + sizeof(struct wb_header));
-	else
-		/* copy the wb code directly following dst_header */
-		memcpy((char *)(dst_header + 1), (char *)wb_start, length);
+	/* copy the wb code directly following dst_header */
+	memcpy((char *)(dst_header + 1), (char *)wb_start, length);
+
+	/*
+	 * Encrypt in place, from random_aes_block on: the header fields the
+	 * boot ROM checks after decryption (length_secure, destination,
+	 * entry_point, code_length) and the code that follows them.
+	 */
+	if (is_encrypted) {
+		err = encrypt_wb_code((u8 *)dst_header, (u8 *)dst_header,
+				      length + sizeof(struct wb_header));
+		if (err)
+			goto fail;
+	}
 
 	if (is_signed)
 		err = sign_wb_code(seg_address, dst_header->length_insecure);

---
base-commit: b5fc0252c90c6949f9b72a727bc87b066a183986
change-id: 20261129-tegra-warmboot-encrypt-cb39882b01f9

Best regards,
--  
Jerome Berclaz <jerome.berclaz@proton.me>

