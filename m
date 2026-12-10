From: Chuan Liu <chuan.liu@amlogic.com>
Subject: [PATCH v2 0/3] opp: Add multi-clock support for cpufreq-dt
Date: Thu, 10 Dec 2026 23:00:58 +0800
Message-Id: <20261210-opp_core-v2-0-ee08f482ac24@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKq+GmsC/0XMywrCMBCF4VcpszaSSWO9rHwPKdKmSTtgOyGRo
 JS8u7EuXP6Hw7dCtIFshEu1QrCJIvFSQu0qMFO3jFbQUBqUVA1iLQV7fzccrEBZWh/7s24GKHc
 frKPXRt3a0hPFJ4f3Jif8rj9ESfwjCQUKo2tzchJlf3DXbn7wSGZveIY25/wBqPg/TqIAAAA=
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796914875; l=2484;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=hXRTOJYwTa6lmwE6ro5J3zuo9GB0I6FrWoNxUPgHNpY=;
 b=pWzUrJExXVgDNC6LO2ySRUIOoVWJeiTvQGntos7QImGEh9lv+KJ7IJiOazmh87l1ANMNGTQYb
 n3AW9qI8VfOCl7rvVDq42ut5fbLDuP1sfp34d7+xJ1lhHMUt25MYdDf
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds multi-clock OPP support to cpufreq-dt by using the
first clock in the OPP table as the primary clock for frequency-based
OPP lookup.

Although the OPP core already provides indexed lookup APIs for
multi-clock tables, the existing cpufreq-dt Energy Model registration
path still calls dev_pm_opp_find_freq_ceil(), which rejects multi-clock
tables through assert_single_clk(). This series replaces that assertion
with assert_clk_index() so that this lookup can use the primary clock as
well. Without this change, multi-clock OPP tables would still fail
during Energy Model registration:

cpufreq_register_em_with_opp()
  -> dev_pm_opp_of_register_em()
    -> dev_pm_opp_calc_power()
      -> dev_pm_opp_find_freq_ceil()
        -> assert_single_clk()

The changes are intentionally kept narrow, leaving other single-clock
restrictions unchanged.

The single-clock and multi-clock tests pass based on cpufreq-dt:
  - Amlogic C3 (1 cluster, 1 clock)
  - Amlogic A9 (2 clusters, 2 clocks)

The corresponding test patches are available here [1].

[1] https://github.com/chuan-aml/linux/commit/61a0f014f33ca73ec77737c13891f5f451b870ba

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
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
      opp: Use the first clock for multi-clock frequency lookup
      opp: Add dev_pm_opp_get_clk_count() to get the OPP clock count
      cpufreq: dt: Support multi-clock OPP tables

 drivers/cpufreq/cpufreq-dt.c | 27 +++++++++++++++++++++++++--
 drivers/opp/core.c           | 37 ++++++++++++++++++++++++++++++++++---
 drivers/opp/opp.h            |  3 ++-
 include/linux/pm_opp.h       |  6 ++++++
 4 files changed, 67 insertions(+), 6 deletions(-)
---
base-commit: e237d3ab5ea30ff98c8ca66457863454ec60e4a8
change-id: 20261130-opp_core-1011347b946d

Best regards,
-- 
Chuan Liu <chuan.liu@amlogic.com>

