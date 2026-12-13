From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 14:23:36 +0100
Subject: [PATCH v2 1/3] arm64: defconfig: Move bq27xxx into a module
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-oneplus-link-bq-fg-v2-1-971328fc8f8e@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1074; i=david@ixit.cz;
 h=from:subject:message-id; bh=/3niVi9pi4yg97/Gr/AdJp+QAb5eXoUocQFMEtbpVNM=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHpxc+4lg6JqO2RGa4XfPRMGiV3XFG82kC5sJG
 ApfmSLqPvCJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax6cXAAKCRBgAj/E00kg
 crpkD/48+rufIxXZFEAv+z9O/26qLzAveUnnAzGv9EtiVvBZ0b2hFpdKjVvBmtZwl1GWCrofG25
 27l2DqIkyTx5JWlFqB4JD3NjzqK5OV8Lx3jERW54qGo8YqCfk8NRMytvyURt+LNnJFRmIBrvYsf
 oqVYoBi65yGDkgk8NGo8JNr7hBKN44H1lkwGcXECm/9tDhbT0I9CVGgXuyP/SIJo2ZbWEvJT7Qc
 NKyjQ4Eqkl0n/VjIfCTMaGz9sh+21KRDRSCZVLvatE6fQc48jVvIPLhHArq6x7XbKxGTWLapW8B
 0wQZjYLnJQR9oJQivyZOIZo1/RsBx8jOqZI9ZhF3txEPwzfs+81dA29nT0vZGo6xFjrG+NWl9TA
 nEtCvcy0x0MSntN194NUfKMdXhF3HHEvAJJYZY4z2ujk8ZrtsbrSPdTvLAFh7mB5B+d+Va3pyqt
 Q2UbXQ8paSl5Uv5MD/TQ3Atq7xToPWt1/j1B90+1IgfBdUSdRQ1SH460hvhNyb6pHeR6mGvyRA2
 e+V/hHsxfixWHwNo7UHpWozBUfV8IMylYV+dLurK+HOuP4fJv8/pPzUedmvsqrZcP+F4qYz4/Te
 uOx5XxzJO/XB2ahhvqoZOGy+loCKWzJG6Kagy2+rC168RGVC/wm86iiFRdKps4iFAwMh50IuHEL
 1Bac+qYpb9SL5wQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

There is no explicit reason for a bq27xxx to be part of the kernel, move
it to the module.

Required enabling link between bq27xxx and pmi8998_charger.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/configs/defconfig | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/configs/defconfig b/arch/arm64/configs/defconfig
index 2b815cdf0b638..0807f3df3d4d2 100644
--- a/arch/arm64/configs/defconfig
+++ b/arch/arm64/configs/defconfig
@@ -756,17 +756,17 @@ CONFIG_POWER_RESET_QCOM_PON=m
 CONFIG_POWER_RESET_TORADEX_EC=m
 CONFIG_POWER_RESET_XGENE=y
 CONFIG_POWER_RESET_SYSCON=y
 CONFIG_POWER_RESET_SYSCON_POWEROFF=y
 CONFIG_SYSCON_REBOOT_MODE=y
 CONFIG_NVMEM_REBOOT_MODE=m
 CONFIG_BATTERY_QCOM_BATTMGR=m
 CONFIG_BATTERY_SBS=m
-CONFIG_BATTERY_BQ27XXX=y
+CONFIG_BATTERY_BQ27XXX=m
 CONFIG_BATTERY_MAX17042=m
 CONFIG_CHARGER_MT6360=m
 CONFIG_CHARGER_BQ25890=m
 CONFIG_CHARGER_BQ25980=m
 CONFIG_CHARGER_RK817=m
 CONFIG_SENSORS_ARM_SCMI=y
 CONFIG_SENSORS_ARM_SCPI=y
 CONFIG_SENSORS_GPIO_FAN=m

-- 
2.55.0

