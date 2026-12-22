From: Chuan Liu <chuan.liu@amlogic.com>
Subject: [PATCH v4 0/3] opp: Add multi-clock support for cpufreq-dt
Date: Tue, 22 Dec 2026 20:30:57 +0800
Message-Id: <20261222-opp_core-v4-0-56dd866779b1@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIFtKmsC/2WNQQ6CMBBFr2K6tqZTChZX3sMYU4YBmgglrWk0h
 LtbcCHG5fuZ92ZigbylwE67iXmKNlg3JFD7HcPODC1xWydmUsgCIBPcjeMNnScOIrE6VqUqapb
 OR0+Nfa6pyzVxZ8PD+ddajrCsn4gU8I1E4MBRZagbAaLKm7Pp7661eEDXsyUT5UaFzf8oueBEQ
 jdKS4NS/avZVtUbNUtqTqhLNDlUyvyq8zy/ASFR4cEYAQAA
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797942663; l=3837;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=5rvoDFQwr/Q/dYTqoEC7nx6QkxvXqvPecUUSSRTag1Q=;
 b=rMf7+xQCJREvGjCRh0d4iOrVnQ4twUwEFpkXYPwBwB2A2x4WK7vb3OStwHWhiMcXSAqQUKmVl
 0WXnRwafFbfBzsk+hIXg03QrStw4qZdkQn8mw2W9Cc/VBfeVSQeUKA4
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series aims to extend cpufreq-dt to support multi-clock OPP tables.

The OPP core already provides support for configuring multiple clocks
through the config_clks callback. However, cpufreq-dt currently relies
on single-clock OPP interfaces in several places.

For cpufreq-dt, use dev_pm_opp_find_freq_ceil_indexed() with clock index
0 to find the target OPP, and pass the selected OPP to
dev_pm_opp_set_opp(). Both APIs can be used for single-clock and
multi-clock OPP tables, so cpufreq-dt uses the same transition path for
both cases.

Additionally, the CPUFreq frequency table initialization and Energy
Model lookup paths are updated to use
dev_pm_opp_find_freq_ceil_indexed() with clock index 0. This allows
these paths to work with multi-clock OPP tables while keeping the
existing semantics of the non-indexed lookup APIs unchanged.

Finally, the initial current OPP detection is updated to use the first
clock for multi-clock tables. This ensures that the OPP core correctly
identifies the initial operating point and maintains the proper voltage
and clock transition order.

The single-clock and multi-clock tests pass based on cpufreq-dt:
  - Amlogic C3 (1 cluster, 1 clock)
  - Amlogic A9 (2 clusters, 2 clocks)

The corresponding test patches are available here [1].

[1] https://github.com/chuan-aml/linux/commit/61a0f014f33ca73ec77737c13891f5f451b870ba

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
Changes in v4:
- Use dev_pm_opp_find_freq_ceil_indexed() and dev_pm_opp_set_opp()
  unconditionally in cpufreq-dt (Viresh)
- Drop dev_pm_opp_get_clk_count() and the associated
  single-clock/multi-clock handling
- Use opp_table->clks[0] to get the current frequency when
  opp_table->clk is not set.
- Use indexed lookup with clock index 0 for current OPP detection in
  both single-clock and multi-clock tables
- Link to v3: https://lore.kernel.org/r/20261218-opp_core-v3-0-5ec89ca51b4a@amlogic.com

Changes in v3:
- Use dev_pm_opp_find_freq_ceil_indexed() in CPUFreq and Energy
  Model lookup paths instead of changing the behavior of
  dev_pm_opp_find_freq_ceil() (Viresh)
- Preserve the existing single-clock handling and non-indexed
  OPP lookup semantics (Viresh)
- Reorder the patches to extend cpufreq-dt multi-clock support
  before updating the OPP lookup paths (Zhongqiu)
- Move multi-clock current OPP detection into a separate patch (Zhongqiu)
- Clarify that the first clock (index 0) is used as the primary
  clock for frequency-based OPP lookup (Zhongqiu)
- Link to v2: https://lore.kernel.org/r/20261210-opp_core-v2-0-ee08f482ac24@amlogic.com

Changes in v2:
- Keep opp_table->clk unset for multi-clock OPP tables.
- Use the primary clock (index 0) for OPP lookup and current OPP
  detection.
- Replace single-clock assertions with assert_clk_index() where needed.
- Add dev_pm_opp_get_clk_count() to distinguish single-clock and
  multi-clock OPP tables.
- Extend cpufreq-dt to use dev_pm_opp_set_opp() for multi-clock OPPs.
- Preserve the existing single-clock OPP handling.
- Add testing on Amlogic C3 (single-clock) and A9 (multi-clock)
  platforms.
- Link to v1: https://lore.kernel.org/r/20261201-opp_core-v1-1-c43c8f010b5f@amlogic.com

---
Chuan Liu (3):
      cpufreq: dt: Support multi-clock OPP tables
      opp: Use indexed lookup for multi-clock OPP consumers
      opp: Detect current OPP for multi-clock tables

 drivers/cpufreq/cpufreq-dt.c |  9 +++++++--
 drivers/opp/core.c           | 16 +++++++++++++---
 drivers/opp/cpu.c            |  2 +-
 drivers/opp/of.c             |  6 +++---
 4 files changed, 24 insertions(+), 9 deletions(-)
---
base-commit: e237d3ab5ea30ff98c8ca66457863454ec60e4a8
change-id: 20261130-opp_core-1011347b946d

Best regards,
-- 
Chuan Liu <chuan.liu@amlogic.com>

