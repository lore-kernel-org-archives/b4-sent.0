From: Shubhakar Gowda <shubakargowdaps@gmail.com>
Date: Mon, 21 Dec 2026 10:07:10 +0000
Subject: [PATCH RFC] ACPI: NFIT: core: Finish the tracked scrub once ARS is
 idle
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-nfit-ars-scrub-spa-v1-1-37bde524e16e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMMQ6DMAwAv4I81xKxAgNrpT6ga9UhJAbcIUU2V
 EiIv5O24510t4OxCht01Q7KHzF55wLuUkGcQh4ZJRUGqql1RA7zIAsGNbSoa482ByTPPnnX1Ck
 2UMJZeZDtN33A/XaF51/a2r84Lt8dHMcJoj65LHsAAAA=
X-Change-ID: 20261221-nfit-ars-scrub-spa-24e4d4150dc5
To: Dan Williams <djbw@kernel.org>, Vishal Verma <vishal.l.verma@intel.com>, 
 Dave Jiang <dave.jiang@intel.com>, 
 Alison Schofield <alison.schofield@intel.com>, 
 Ira Weiny <iweiny@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Len Brown <lenb@kernel.org>
Cc: nvdimm@lists.linux.dev, linux-acpi@vger.kernel.org, 
 Shubhakar Gowda <shubakargowdaps@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797847631; l=6805;
 i=shubakargowdaps@gmail.com; s=20261221; h=from:subject:message-id;
 bh=SvyC5hrG0aoITAiLMuYQQ0Kh88xrLdqCzVJ94RML0AE=;
 b=oLBZUMD+vIPCLqu2exAyUqs05IugAetDN5s/xYThCGJeOeOKDxCaI6xsXqDElnvwwMUBBfICE
 gK68IGoVhX3Ay+1w969gKjwryDg8t+KnTuwYDlaF+bJ/iyjI/ZEdjJX
X-Developer-Key: i=shubakargowdaps@gmail.com; a=ed25519;
 pk=XDfsxk/9EW/oYTxPllKS5sE2KyGwxHXWXFJQAO3cpq4=
X-Endpoint-Received: by B4 Relay for shubakargowdaps@gmail.com/20261221 with auth_id=1947
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A short scrub is started with ND_ARS_RETURN_PREV_DATA, which per ACPI
(Start ARS, Flags Bit[1]) makes the firmware "return data from a
previous scrub, if any, without starting a new scrub". ARS is system
scope and only the results of the most recent scrub are kept, so the
data returned can belong to a different SPA range than the one that was
requested. ars_complete() however only completes the scrub tracked in
acpi_desc->scrub_spa if the range reported by ARS Status overlaps and
covers that SPA, and otherwise leaves scrub_spa set.

On a platform with NVDIMM-N and two SPA ranges ("platform A") the
firmware is busy with its own ARS at nfit init time, so the scrubs are
deferred to acpi_nfit_scrub() and the long scrub of range 1 is retried
on -EBUSY once a second for about six minutes. Afterwards the short
scrubs run and ARS Status keeps returning range 2 (64G), the last
scrub, even for the short scrub of range 1:

  ARS: range 1 ARS start short (0)    <- scrub_spa = range 1
  (ARS Status: range 2, 64G, status 0)
  ARS: range 2 ARS start short (0)    <- WARN, scrub_spa still range 1
  nd_region region1: scrub start while range 1 active
  WARNING: drivers/acpi/nfit/core.c:__acpi_nfit_scrub+0x37a/0x3a0 [nfit]

so the next ars_start() trips dev_WARN_ONCE() (fatal with panic_on_warn),
and the NVDIMM_REVALIDATE_POISON notification for range 1's region is
never sent.

__acpi_nfit_scrub() only reaches ars_complete_all() when the status
query returned neither -EBUSY nor -ENOSPC, i.e. ARS is idle and any
scrub started by the kernel is over. Finish the still-tracked scrub at
that point, with the same bookkeeping and notification as
ars_complete() (factored out into ars_finish()), instead of carrying it
over to the next ars_start().

Testing:
 - Platform A: 3 module reload cycles of 7 minutes each with the stock
   nfit and 3 with this patch, plus three cold boots of the stock kernel
   (warning after 346, 348 and 378 seconds). The warning reproduced in
   every stock run and in none of the patched runs.
 - Platform B (NVDIMM-N, 12 ranges) and platform C (2 ranges) do not
   reproduce it with the stock module. On platform B ARS Status reports
   the requested range for each short scrub (debug trace, including the
   deferred path on a module reload while the firmware ARS was busy), so
   ars_complete() matches every range. With this patch platform B still
   starts and completes each of its 12 ranges exactly once. The patch
   was not run on platform C.
 - Platform B with a test shim in ars_get_status() that overwrites the
   reported range with a fixed one, to emulate firmware returning a
   single global previous result (the real platform B firmware does
   not): stock nfit warned in 2/2 runs, this patch in 0/2. This is an
   emulation of the firmware behaviour, run against the real ARS
   commands.
 - ndctl unit tests on nfit_test (v7.0 base): results identical with
   and without this patch. clear, pmem-errors, inject-error and
   btt-errors fail identically on both in the VM used (mount failure
   and EIO on write where clear-on-write is expected), align is skipped.
 - checkpatch --strict clean. Not tested on other firmware or with
   panic_on_warn.

This patch and its analysis were produced with the help of an AI coding
assistant (Devin), which also ran the hardware and nfit_test runs
described above on lab machines.

Link: https://access.redhat.com/kb/6929751
Fixes: d3abaf43bab8 ("acpi, nfit: Fix Address Range Scrub completion tracking")
Signed-off-by: Shubhakar Gowda <shubakargowdaps@gmail.com>
---
Sending as RFC: I could reproduce this on one platform only. The other two
I tried report the requested range for short scrubs and never hit it; one
of them was checked with a test shim that emulates the first platform's
behaviour. The explanation in the commit message comes from debug traces
and the ACPI Start ARS / Query ARS Status description. I have not tested
panic_on_warn.

A smaller alternative would be to only clear acpi_desc->scrub_spa at the
same place (8 added lines). It silences the warning as well but does not
send NVDIMM_REVALIDATE_POISON for the unmatched range, so I preferred
finishing the scrub through the common helper. Happy to switch if you
prefer the smaller change.
---
 drivers/acpi/nfit/core.c | 34 +++++++++++++++++++++++++---------
 1 file changed, 25 insertions(+), 9 deletions(-)

diff --git a/drivers/acpi/nfit/core.c b/drivers/acpi/nfit/core.c
index 591d26083..36630faab 100644
--- a/drivers/acpi/nfit/core.c
+++ b/drivers/acpi/nfit/core.c
@@ -2434,13 +2434,27 @@ static int ars_get_status(struct acpi_nfit_desc *acpi_desc)
 	return cmd_rc;
 }
 
+static void ars_finish(struct acpi_nfit_desc *acpi_desc,
+		       struct nfit_spa *nfit_spa)
+{
+	struct nd_region *nd_region = nfit_spa->nd_region;
+	struct device *dev;
+
+	acpi_desc->scrub_spa = NULL;
+	if (nd_region) {
+		dev = nd_region_dev(nd_region);
+		nvdimm_region_notify(nd_region, NVDIMM_REVALIDATE_POISON);
+	} else {
+		dev = acpi_desc->dev;
+	}
+	dev_dbg(dev, "ARS: range %d complete\n", nfit_spa->spa->range_index);
+}
+
 static void ars_complete(struct acpi_nfit_desc *acpi_desc,
 		struct nfit_spa *nfit_spa)
 {
 	struct nd_cmd_ars_status *ars_status = acpi_desc->ars_status;
 	struct acpi_nfit_system_address *spa = nfit_spa->spa;
-	struct nd_region *nd_region = nfit_spa->nd_region;
-	struct device *dev;
 
 	lockdep_assert_held(&acpi_desc->init_mutex);
 	/*
@@ -2470,13 +2484,7 @@ static void ars_complete(struct acpi_nfit_desc *acpi_desc,
 	} else
 		return;
 
-	acpi_desc->scrub_spa = NULL;
-	if (nd_region) {
-		dev = nd_region_dev(nd_region);
-		nvdimm_region_notify(nd_region, NVDIMM_REVALIDATE_POISON);
-	} else
-		dev = acpi_desc->dev;
-	dev_dbg(dev, "ARS: range %d complete\n", spa->range_index);
+	ars_finish(acpi_desc, nfit_spa);
 }
 
 static int ars_status_process_records(struct acpi_nfit_desc *acpi_desc)
@@ -2852,6 +2860,14 @@ static unsigned int __acpi_nfit_scrub(struct acpi_nfit_desc *acpi_desc,
 	}
 
 	ars_complete_all(acpi_desc);
+	/*
+	 * ARS is idle (-EBUSY and -ENOSPC returned above), so a scrub started
+	 * by the kernel is over even if its results could not be matched to
+	 * ->scrub_spa: a short scrub (ND_ARS_RETURN_PREV_DATA) may return the
+	 * results of an earlier scrub of a different range.
+	 */
+	if (acpi_desc->scrub_spa)
+		ars_finish(acpi_desc, acpi_desc->scrub_spa);
 	list_for_each_entry(nfit_spa, &acpi_desc->spas, list) {
 		enum nfit_ars_state req_type;
 		int rc;

---
base-commit: 1e61db4fe7c354e8414e0ea90424301678ab0d41
change-id: 20261221-nfit-ars-scrub-spa-24e4d4150dc5

Best regards,
--  
Shubhakar Gowda <shubakargowdaps@gmail.com>

