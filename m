From: Patrick Fischer <admin@tsv-stahl-riesa.de>
Date: Mon, 07 Dec 2026 00:29:09 +0100
Subject: [PATCH v2] clk: tegra: tegra124-emc: Skip timings whose parent
 rate cannot be set
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-upstream-clk-emc-parent-v2-1-7fe4bfb6625d@tsv-stahl-riesa.de>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WPyw6CMBBFf4V07RimBFBX/odhUdpBqrzSKY2G8
 O8WdGsym5Pce09mEUzOEotLsghHwbIdhwjykAjdquFOYE1kIVNZIKYlzBN7R6oH3T2Beg2TcjR
 4yHI0qdHNuTYnEduTo8a+9uVb9WWe6wdpv81tidayH917Vwfccj8L4l9LQEAosoJI5aWMd/Ucg
 L1qO9j+UEdDolrX9QNq+7tV2QAAAA==
X-Change-ID: 20261107-upstream-clk-emc-parent-351d0dcf9bd8
To: Prashant Gaikwad <pgaikwad@nvidia.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, 
 Mikko Perttunen <mperttunen@nvidia.com>, 
 Svyatoslav Ryhel <clamor95@gmail.com>
Cc: Thierry Reding <treding@nvidia.com>, linux-clk@vger.kernel.org, 
 linux-tegra@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable+noautosel@kernel.org, Patrick Fischer <admin@tsv-stahl-riesa.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796599751; l=7237;
 i=admin@tsv-stahl-riesa.de; s=20261020; h=from:subject:message-id;
 bh=CG807k93mexSqtfjn982fQUD1evBV7CGsY376RdAqvU=;
 b=MURVHXt/MmyQEB1uZSCtjF+uidioh8ADqOHgdsXRkPmIZX3cswhv6XhAuOIVJwwgbpGVBZVy1
 VarZHFIibmLBOvuth/qp82CA70T5PELpDw0IM9j2hVOgTAG3J8gGX6L
X-Developer-Key: i=admin@tsv-stahl-riesa.de; a=ed25519;
 pk=D+v6EloYcEY9PIUHFyTM5sqcGIU/fIXzLUdkR8vjAtk=
X-Endpoint-Received: by B4 Relay for admin@tsv-stahl-riesa.de/20261020 with auth_id=1251
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each EMC timing names a parent clock and the rate that parent has to run
at. On Tegra114, PLLM is registered with TEGRA_PLL_FIXED, so its rate
cannot be changed, but device trees contain timings on pll_m at rates
the bootloader may not have set up. In mainline the ASUS TF701T has 528
and 792 MHz timings with pll_m at 792 MHz. On a Tegra Note 7 with
Svyatoslav's device tree (not in mainline yet) the timings ask for
792 MHz while the bootloader leaves PLLM at 408 MHz.

emc_set_timing() calls clk_set_rate() on the parent, which succeeds
without changing anything, and then loads the 792 MHz timing while the
EMC runs at 408 MHz. On the Tegra Note 7 that gives a refresh interval
of about 15 us instead of 7.7 us (DDR3 allows 7.8 us), and the clock
core then reports 408 MHz, so later requests for 408 MHz keep the
792 MHz register values.

Skip timings whose parent cannot be rounded to the requested rate when
loading them, so that the highest reachable timing is used instead.
load_one_timing_from_dt() drops its reference to the parent and returns
-ERANGE for such a timing. On Tegra124 PLLM is not fixed, so its
timings should all stay; this was not tested on Tegra124.

Claude Code traced the rate change through the EMC clock code.

Fixes: cf561283254d ("clk: tegra: set up proper EMC clock implementation for Tegra114")
Cc: stable+noautosel@kernel.org # needs the Tegra114 EMC auto-calibration fixes
Signed-off-by: Patrick Fischer <admin@tsv-stahl-riesa.de>
---
Thierry, Mikko, Jon: Brian would like a review from NVIDIA before he
takes this patch [2]. Could one of you have a look?

Tested on a Tegra Note 7 (Tegra114, P1640) on 28 November 2026 with this
version on top of v7.3 and Svyatoslav's tegratab device tree: both 792
MHz timings on pll_m are skipped at boot ("pll_m cannot run at 792000000
Hz, skipping"), the boot log shows no other warnings than with v1, and
the EMC runs at 624 MHz on pll_c. During a 10 min memory test, in which
actmon asked for 792 MHz in 170 of 230 passes, the EMC stayed at 624 MHz
on pll_c without errors. Before this patch, an actmon request for 792
MHz left the EMC at 408 MHz with the 792 MHz register values. v1 had
passed a 3 h 20 min memory test in the same setup, together with the EMC
series below, and a host test of load_timings_from_dt() with the Tegra
Note 7 timings gives the same result for v1 and v2.

Not tested on the ASUS TF701T, the only Tegra114 board in mainline with
EMC timings. Svyatoslav, if its bootloader does not run PLLM at
792 MHz, this patch drops its 528 and 792 MHz timings. Could you check
which rate PLLM has there?

This came up together with a series for the Tegra114 EMC driver,
"memory: tegra114-emc: Fix bus width and pad auto-calibration" [1].
Krzysztof has applied patches 1-5 of it to the memory controller tree
for v7.5, among them 3b8f59b6feda ("memory: tegra114-emc: Stop clearing
EMC_AUTO_CAL_CONFIG"), which is in linux-next now. This patch builds
without it, but please do not let it land in a release without that
commit: this patch moves the EMC from 408 MHz with the wrong register
values to a real 624 MHz on pll_c, and both kernel panics I saw on a
change to 624 MHz were with the pad auto-calibration cleared. For the
same reason it is not marked for stable and asks to be left out of
AUTOSEL, despite the Fixes tag: I could not show that the wrong register
values cause failures, while 624 MHz without calibration did.

[1] https://lore.kernel.org/r/20261111-upstream-emc-t114-v1-0-54d9e1bceb6a@tsv-stahl-riesa.de
[2] https://lore.kernel.org/r/179554070638.342734.6160657540275227565.b4-review@b4

As Svyatoslav confirmed, PLLM does not have to be fixed on Tegra114, so
the proper fix would be to make it scalable, as the downstream kernel
does. Until then, this keeps the EMC from running with register values
for another rate.

Tool use (see Documentation/process/generated-content.rst): the patch,
its changelog and this note were prepared with an LLM coding assistant
(Claude Code). It traced the rate change through the EMC clock code,
read the EMC registers on the device, wrote the code change and drafted
the texts from my measurements and instructions. I reviewed the change;
the tests ran on my device.
---
Changes in v2:
- Move the parent rate check into load_one_timing_from_dt(), which now
  puts the parent clock itself and returns -ERANGE for a timing to
  skip, so the clk_put() is no longer asymmetric (Thierry [3]).
- Add up num_timings at the end with "num_timings += i" instead of
  adding child_count first and subtracting the skipped ones (Thierry).
- Commit message: name the TF701T as the mainline board with pll_m
  timings; the Tegra Note 7 timings are not in mainline yet.
- One sentence in the commit message on what the coding assistant did.
- No functional change; tested again on the device, see above.
- Rebased onto the current clk-next.
- [3] https://lore.kernel.org/r/awa1pk-vFb_zq75r@orome
- Link to v1: https://patch.msgid.link/20261111-upstream-clk-emc-parent-v1-1-636eea572572@tsv-stahl-riesa.de
---
 drivers/clk/tegra/clk-tegra124-emc.c | 28 ++++++++++++++++++++++++----
 1 file changed, 24 insertions(+), 4 deletions(-)

diff --git a/drivers/clk/tegra/clk-tegra124-emc.c b/drivers/clk/tegra/clk-tegra124-emc.c
index 0fc74808fe39..d1351ed58d22 100644
--- a/drivers/clk/tegra/clk-tegra124-emc.c
+++ b/drivers/clk/tegra/clk-tegra124-emc.c
@@ -422,6 +422,22 @@ static int load_one_timing_from_dt(struct tegra_clk_emc *tegra,
 		return -EINVAL;
 	}
 
+	/*
+	 * The register values of a timing are only valid at its rate.
+	 * If the parent cannot provide the parent rate, for example
+	 * because the PLL has a fixed rate, the EMC would run at a
+	 * different rate with these values. Tell the caller to skip
+	 * such a timing.
+	 */
+	if (clk_round_rate(timing->parent, timing->parent_rate) !=
+	    timing->parent_rate) {
+		pr_warn("timing %pOF: %s cannot run at %lu Hz, skipping\n",
+			node, __clk_get_name(timing->parent),
+			timing->parent_rate);
+		clk_put(timing->parent);
+		return -ERANGE;
+	}
+
 	timing->parent_index = i;
 	return 0;
 }
@@ -455,22 +471,26 @@ static int load_timings_from_dt(struct tegra_clk_emc *tegra,
 		return -ENOMEM;
 
 	timings_ptr = tegra->timings + tegra->num_timings;
-	tegra->num_timings += child_count;
 
 	for_each_child_of_node_scoped(node, child) {
-		struct emc_timing *timing = timings_ptr + (i++);
+		struct emc_timing *timing = timings_ptr + i;
 
 		err = load_one_timing_from_dt(tegra, timing, child);
+		/* the parent cannot provide the rate of this timing */
+		if (err == -ERANGE)
+			continue;
 		if (err) {
 			kfree(tegra->timings);
 			return err;
 		}
 
 		timing->ram_code = ram_code;
+		i++;
 	}
 
-	sort(timings_ptr, child_count, sizeof(struct emc_timing),
-	     cmp_timings, NULL);
+	tegra->num_timings += i;
+
+	sort(timings_ptr, i, sizeof(struct emc_timing), cmp_timings, NULL);
 
 	return 0;
 }

---
base-commit: 4992daa9782e3237a66c29d9116e919b60f6b380
change-id: 20261107-upstream-clk-emc-parent-351d0dcf9bd8

Best regards,
--  
Patrick Fischer <admin@tsv-stahl-riesa.de>

