From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Wed, 16 Dec 2026 16:52:59 +0100
Subject: [PATCH v2 1/2] mach-snapdragon: fix PIE
 LNX_KRNL_IMG_TEXT_OFFSET_BASE default
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-qcom-pie-button-fixes-v2-1-3bbe9669c42e@gmail.com>
References: <20261216-qcom-pie-button-fixes-v2-0-3bbe9669c42e@gmail.com>
In-Reply-To: <20261216-qcom-pie-button-fixes-v2-0-3bbe9669c42e@gmail.com>
To: Sumit Garg <sumit.garg@kernel.org>, u-boot-qcom@groups.io, 
 u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797436379; l=1056;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=UQR7SeYuz54d1sPKyzqAOMKgr7K1+oKMyWA4EA2wubE=;
 b=t0tqldCs+8asUBTHpuL7pz+WwOKknZv0/hyi2kQE5NMZ1KIpv37kosBCMqmaz50mOvjq8r9Qh
 Ai3AZQovrRzBVKa+0rHFHURNZIKJgQ619bKfpFffDWOw3HTxt0wjj8b
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qcom_defconfig enables CONFIG_POSITION_INDEPENDENT, which sets
CONFIG_TEXT_BASE to 0x0. Because LNX_KRNL_IMG_TEXT_OFFSET_BASE still
defaults to 0x80000000 on ARCH_SNAPDRAGON, TEXT_OFFSET in the ARM64
Image header (CONFIG_TEXT_BASE - CONFIG_LNX_KRNL_IMG_TEXT_OFFSET_BASE)
underflows to 0xffffffff80000000.

Default LNX_KRNL_IMG_TEXT_OFFSET_BASE to TEXT_BASE when
POSITION_INDEPENDENT is enabled so the Image header emits
text_offset=0x0 while non-PIE Snapdragon boards keep 0x80000000.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 arch/arm/mach-snapdragon/Kconfig | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/mach-snapdragon/Kconfig b/arch/arm/mach-snapdragon/Kconfig
index 2c182c7b..595e52c8 100644
--- a/arch/arm/mach-snapdragon/Kconfig
+++ b/arch/arm/mach-snapdragon/Kconfig
@@ -24,6 +24,7 @@ config SYS_MALLOC_LEN
 	default 0x800000
 
 config LNX_KRNL_IMG_TEXT_OFFSET_BASE
+	default TEXT_BASE if POSITION_INDEPENDENT
 	default 0x80000000
 
 config SPL_SHARES_INIT_SP_ADDR

-- 
2.56.1

