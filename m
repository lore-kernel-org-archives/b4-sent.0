From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 17:44:34 +0100
Subject: [PATCH 2/2] arm64: defconfig: Enable Maxim MAX1720x fuel gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-pixel3-max1720x-v1-2-827edcc51ca5@ixit.cz>
References: <20261208-pixel3-max1720x-v1-0-827edcc51ca5@ixit.cz>
In-Reply-To: <20261208-pixel3-max1720x-v1-0-827edcc51ca5@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, 
 Dimitri Fedrau <dimitri.fedrau@liebherr.com>, 
 Dimitri Fedrau <dima.fedrau@gmail.com>, 
 Thomas Antoine <t.antoine@uclouvain.be>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=995; i=david@ixit.cz;
 h=from:subject:message-id; bh=V9gAFGFIHMUjxk71Duob0p74GWhe0W6hjd8ItVl4vlo=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDP14rJrVbE1zKm26+QfGbwjmX1d3oNsxBA0C
 1QOZWNWC4CJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgz9QAKCRBgAj/E00kg
 ctqWEACUqjDR7Z3DEQMmhysbvPgiA+Z+ubG275R5FmDwl/whq351flhOCCJWQW84sUiRZB7pgJb
 XAcBNVIpsp0OLIj7NOHoRpJfyjWiAACXS4Z38xUfHR4OuFzDCwQyeZp57himV1LSO6aX15jucrz
 rXWqTIHISOHchgXKI9w3WUV1jcVz+5DXeYaap/XxqyihGA0HV5Q4c9TrXE6indwKy0abhx/Cm5Y
 v3G7HvtAU7UDarJ/2qBUijvcTkGHgO3pq1D0pnAmeftL8EU2LXKVh8I+t5QTcLvz5jTT2pnPK4F
 nXUBbPcEI8gOoCmL4UjoaT/eOM4ycB1DJeeIBU5Pok7iPW6dmw+jYCuDVQFtGF0oqRv7J2TurHU
 t4zrK2k52jf2E68e0C3zf3S/VYTgiVaDdR8KAjYC/1/CLwxvZmnYjpdt0fBAj/r2p0ENQSVClbh
 /QJdsxjrrgjDyWjFQsNBtHm81pbiAF5o3jhKGZ0KPLScNHo6piKtM+BPv79MS99Be5F2V0wdtau
 5d8YplbOwCFOsoaPe7WNDsXXsx0J2rONqg32Sxt5DAzK4OcQ2rpuiECeNtlVLpw/B2Pcib1HfpF
 /62j9GlOScP4t6/MzyS7ogRnCGXZ4d6gBTTI3gppfA7o/eCLcVj3L/XZLbCWL6xBSJY+16+QkJW
 ykXbZfZq9L30hIA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the Maxim MAX17201/MAX17205 fuel gauge driver as a module, as
used on Google Pixel 3 (blueline) and Pixel 3 XL (crosshatch).

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/configs/defconfig | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/configs/defconfig b/arch/arm64/configs/defconfig
index 815d609dcab7f..252737400e368 100644
--- a/arch/arm64/configs/defconfig
+++ b/arch/arm64/configs/defconfig
@@ -758,16 +758,17 @@ CONFIG_POWER_RESET_XGENE=y
 CONFIG_POWER_RESET_SYSCON=y
 CONFIG_POWER_RESET_SYSCON_POWEROFF=y
 CONFIG_SYSCON_REBOOT_MODE=y
 CONFIG_NVMEM_REBOOT_MODE=m
 CONFIG_BATTERY_QCOM_BATTMGR=m
 CONFIG_BATTERY_SBS=m
 CONFIG_BATTERY_BQ27XXX=y
 CONFIG_BATTERY_MAX17042=m
+CONFIG_BATTERY_MAX1720X=m
 CONFIG_CHARGER_MT6360=m
 CONFIG_CHARGER_BQ25890=m
 CONFIG_CHARGER_BQ25980=m
 CONFIG_CHARGER_RK817=m
 CONFIG_SENSORS_ARM_SCMI=y
 CONFIG_SENSORS_ARM_SCPI=y
 CONFIG_SENSORS_GPIO_FAN=m
 CONFIG_SENSORS_JC42=m

-- 
2.55.0

