From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 14:23:37 +0100
Subject: [PATCH v2 2/3] arm64: defconfig: Add modules for Qualcomm charger
 and RRADC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-oneplus-link-bq-fg-v2-2-971328fc8f8e@ixit.cz>
References: <20261213-oneplus-link-bq-fg-v2-0-971328fc8f8e@ixit.cz>
In-Reply-To: <20261213-oneplus-link-bq-fg-v2-0-971328fc8f8e@ixit.cz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1509; i=david@ixit.cz;
 h=from:subject:message-id; bh=E4uNNxuPydurm3gtMFlUXRqsapLuU2XxJIMKf5PLiFw=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHpxcf7hLkowigHdUCTAZXXyCevik6Biew0xAf
 c3rbYECOwCJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax6cXAAKCRBgAj/E00kg
 cracD/4k00ghH/F/IKQ6kNbAkaM15x6tmuudg5SP4B6H3U6UJAmytGQvok04kuP4kQVL1byIpuH
 Lip9LwKZiq3KZQHWXCFjoTLy1wzSATpTxcjBir2j95rMvYZiIkRWcvlrJlyTcUSoV6BMyYdAHsV
 /UImsgA7ln5xBJ/3hfZvcpgKy9p1ARMBqS826HOnSx3+wSif/w9DTvn4MIr8Zw3y7RkEQh+VWGb
 3tRiJBJKMsHS5wGJGi3azcZzHJoCQyASi1SzROOFjqgo98Uw37mp+W/7xW65IJamWBXWF/xHHIr
 FNIh/95bEIgUOtk1DDyCNcIDCPHP2SMvqcflJe77bQzo5tQrSFmGs781AxtSGhCB1zTSgQVXDom
 3/CkdxDKCQ7qE0dFd4KtwRQEKIDYt7R53onSHDIzMADq/LM1FKrk8KgWhU8f7QbPtP8w5w//aeN
 rjdkTHPrr1r4TzTuOhKIVHNjAUawYCGWQU5Gjh8iYrdUz96FYmtKAgTVUC7S6ewIx1orGRLLZly
 GlxLYbbQZX2u8DIQXMnYmpMwPrMfKE+isJVhZun8rmD0h/krglWAsYeIJkVRXKwY33cxQceM3Ke
 cAk1jKondScABDfdEqMI5roy1wI8WRggtkh8B8inKp9raQF7M2DnWauFTwohuTXjslYqkTcBDN3
 FfBI2PJsC3Crekg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The charger will become dependency as bq27xxx will gain link to the
charger for OnePlus 6 / 6T.

RRADC is a dependency for a SMB2 IO channels.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/configs/defconfig | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/configs/defconfig b/arch/arm64/configs/defconfig
index 0807f3df3d4d2..8710f49d6696d 100644
--- a/arch/arm64/configs/defconfig
+++ b/arch/arm64/configs/defconfig
@@ -762,16 +762,17 @@ CONFIG_NVMEM_REBOOT_MODE=m
 CONFIG_BATTERY_QCOM_BATTMGR=m
 CONFIG_BATTERY_SBS=m
 CONFIG_BATTERY_BQ27XXX=m
 CONFIG_BATTERY_MAX17042=m
 CONFIG_CHARGER_MT6360=m
 CONFIG_CHARGER_BQ25890=m
 CONFIG_CHARGER_BQ25980=m
 CONFIG_CHARGER_RK817=m
+CONFIG_CHARGER_QCOM_SMB2=m
 CONFIG_SENSORS_ARM_SCMI=y
 CONFIG_SENSORS_ARM_SCPI=y
 CONFIG_SENSORS_GPIO_FAN=m
 CONFIG_SENSORS_JC42=m
 CONFIG_SENSORS_MACSMC_HWMON=m
 CONFIG_SENSORS_MR75203=m
 CONFIG_SENSORS_LM75=m
 CONFIG_SENSORS_LM90=m
@@ -808,16 +809,17 @@ CONFIG_RZG2L_THERMAL=y
 CONFIG_RZG3E_THERMAL=y
 CONFIG_RZG3S_THERMAL=m
 CONFIG_TEGRA_SOCTHERM=m
 CONFIG_TEGRA_BPMP_THERMAL=m
 CONFIG_GENERIC_ADC_THERMAL=m
 CONFIG_QCOM_TSENS=y
 CONFIG_QCOM_SPMI_ADC_TM5=m
 CONFIG_QCOM_SPMI_ADC_TM5_GEN3=m
+CONFIG_QCOM_SPMI_RRADC=m
 CONFIG_QCOM_SPMI_TEMP_ALARM=m
 CONFIG_QCOM_LMH=m
 CONFIG_UNIPHIER_THERMAL=y
 CONFIG_KHADAS_MCU_FAN_THERMAL=m
 CONFIG_WATCHDOG=y
 CONFIG_XILINX_WATCHDOG=m
 CONFIG_XILINX_WINDOW_WATCHDOG=m
 CONFIG_SL28CPLD_WATCHDOG=m

-- 
2.55.0

