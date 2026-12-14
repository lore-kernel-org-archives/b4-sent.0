From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:03 -0800
Subject: [PATCH RFC 02/21] selftests/mm: add basic HugeTLB reservation
 accounting test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-2-643564f4f9c6@google.com>
References: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
In-Reply-To: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>, Muchun Song <muchun.song@linux.dev>, 
 Oscar Salvador <osalvador@suse.de>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aveline Noir <jm5905938@gmail.com>, 
 Chris Mason <mason@kernel.org>, David Carlier <devnexen@gmail.com>, 
 Gregory Price <gourry@gourry.net>, Hanxiang Xu <xuhx@hust.edu.cn>, 
 Hongfu Li <lihongfu@kylinos.cn>, Jianyue Wu <wujianyue000@gmail.com>, 
 Jinmeng Zhou <zhoujinmeng@bytedance.com>, 
 "Jose A. Perez de Azpillaga" <azpijr@gmail.com>, 
 Josef Bacik <josef@toxicpanda.com>, Joshua Hahn <joshua.hahnjy@gmail.com>, 
 Kaitao Cheng <kaitao.cheng@linux.dev>, 
 Karl Mehltretter <kmehltretter@gmail.com>, 
 Lance Yang <lance.yang@linux.dev>, Lisa Wang <wyihan@google.com>, 
 Usama Arif <usama.arif@linux.dev>, Wupeng Ma <mawupeng1@huawei.com>, 
 Zhao Li <enderaoelyther@gmail.com>, Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=27427;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=Nc8sLARAKd/iSUNvrLXGywip8YipXSmHlGEoCVuNiXA=;
 b=A7FunqW/SejBpg81S9FemXL4eIo+UXTXuLdC5jLEsUnMf8caLLA/CZGUQYljXhuLpArTeEnlH
 xxsF8SOwxxBAJLyTNUc85gsgnSDp4OVXGDtL44DzOT/x48A+CI8KAKV
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a HugeTLB reservation accounting selftest that pairs a userspace
reference model with real kernel operations across a single pool,
subpool, and shared mapping.

Checking userspace-visible kernel counters (pool totals, free counts,
reserved counts, surplus counts, filesystem block statistics, and file
size) against the reference model after every transition catches
accounting drift without duplicating expected-value formulas in every
test case. Keeping the reference model and the kernel syscall wrappers
in separate helpers with mirroring state structures and matching action
signatures allows subsequent tests to extend both incrementally.

Start with basic reservation and full release parameterized across all
five subpool mount configurations (no subpool, zero minimum size,
minimum-only, maximum-only, and both minimum and maximum limits),
covering upfront minimum-size reserves, reserving and fully unreserving
within the floor, and clean mapping and subpool teardown.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/mm/Makefile                |   4 +
 .../selftests/mm/hugetlb_accounting_kernel.c       | 257 ++++++++++++++++
 .../selftests/mm/hugetlb_accounting_kernel.h       |  49 +++
 .../selftests/mm/hugetlb_accounting_model.h        | 333 +++++++++++++++++++++
 .../testing/selftests/mm/hugetlb_accounting_test.c | 226 ++++++++++++++
 tools/testing/selftests/mm/run_vmtests.sh          |   1 +
 6 files changed, 870 insertions(+)

diff --git a/tools/testing/selftests/mm/Makefile b/tools/testing/selftests/mm/Makefile
index 4caa8f85f94aa..286e83cb6d3b4 100644
--- a/tools/testing/selftests/mm/Makefile
+++ b/tools/testing/selftests/mm/Makefile
@@ -7,6 +7,8 @@
 
 LOCAL_HDRS += $(selfdir)/mm/local_config.h_gen $(top_srcdir)/mm/gup_test.h
 LOCAL_HDRS += $(selfdir)/mm/mseal_helpers.h
+LOCAL_HDRS += $(selfdir)/mm/hugetlb_accounting_model.h
+LOCAL_HDRS += $(selfdir)/mm/hugetlb_accounting_kernel.h
 
 include local_config.mk
 
@@ -97,6 +99,7 @@ TEST_GEN_FILES += split_huge_page_test
 TEST_GEN_FILES += ksm_tests
 TEST_GEN_FILES += ksm_functional_tests
 TEST_GEN_FILES += mdwe_test
+TEST_GEN_FILES += hugetlb_accounting_test
 TEST_GEN_FILES += hugetlb_fault_after_madv
 TEST_GEN_FILES += hugetlb_madv_vs_map
 TEST_GEN_FILES += hugetlb_dio
@@ -198,6 +201,7 @@ $(OUTPUT)/uffd-unit-tests: uffd-common.c
 $(OUTPUT)/uffd-wp-mremap: uffd-common.c
 $(OUTPUT)/protection_keys: pkey_util.c
 $(OUTPUT)/pkey_sighandler_tests: pkey_util.c
+$(OUTPUT)/hugetlb_accounting_test: hugetlb_accounting_kernel.c
 
 ifeq ($(ARCH),x86_64)
 BINARIES_32 := $(patsubst %,$(OUTPUT)/%,$(BINARIES_32))
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
new file mode 100644
index 0000000000000..1367b6d2ee3cd
--- /dev/null
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
@@ -0,0 +1,257 @@
+// SPDX-License-Identifier: GPL-2.0
+/*
+ * Real-kernel syscall counterparts for HugeTLB reservation and allocation
+ * accounting tests.
+ */
+#define _GNU_SOURCE
+#include <errno.h>
+#include <fcntl.h>
+#include <mm/file_utils.h>
+#include <mm/hugepage_settings.h>
+#include <stdio.h>
+#include <stdlib.h>
+#include <string.h>
+#include <sys/mman.h>
+#include <sys/mount.h>
+#include <unistd.h>
+
+#include "hugetlb_accounting_kernel.h"
+
+int read_hugetlb_sysfs(unsigned long hpage_size, const char *attr,
+		       unsigned long *val)
+{
+	char path[128];
+
+	snprintf(path, sizeof(path),
+		 "/sys/kernel/mm/hugepages/hugepages-%lukB/%s",
+		 hpage_size / 1024, attr);
+	return read_num(path, val);
+}
+
+int write_hugetlb_sysfs(unsigned long hpage_size, const char *attr,
+			unsigned long val)
+{
+	char path[128];
+
+	snprintf(path, sizeof(path),
+		 "/sys/kernel/mm/hugepages/hugepages-%lukB/%s",
+		 hpage_size / 1024, attr);
+	return write_num(path, val);
+}
+
+int kernel_init_system_state(struct kernel_system_state *ksys,
+			     unsigned long hpage_size, long nr_hugepages)
+{
+	unsigned long surplus;
+	int err;
+
+	memset(ksys, 0, sizeof(*ksys));
+
+	err = write_hugetlb_sysfs(hpage_size, "nr_overcommit_hugepages", 0);
+	if (err)
+		return err;
+
+	hugetlb_set_nr_pages(hpage_size, nr_hugepages);
+
+	if (read_hugetlb_sysfs(hpage_size, "surplus_hugepages", &surplus) ||
+	    hugetlb_nr_pages(hpage_size) != (unsigned long)nr_hugepages ||
+	    hugetlb_free_pages(hpage_size) != (unsigned long)nr_hugepages ||
+	    hugetlb_nr_resv_pages(hpage_size) != 0 ||
+	    surplus != 0)
+		return -EBUSY;
+
+	ksys->h = calloc(1, sizeof(*ksys->h));
+	if (!ksys->h)
+		return -ENOMEM;
+
+	ksys->h->hpage_size = hpage_size;
+	return 0;
+}
+
+void kernel_cleanup_system_state(struct kernel_system_state *ksys)
+{
+	if (ksys->rm)
+		kernel_destroy_resv_map(ksys);
+	if (ksys->spool)
+		kernel_umount_subpool(ksys);
+	free(ksys->h);
+	ksys->h = NULL;
+}
+
+int kernel_mount_subpool(struct kernel_system_state *ksys,
+			 long min_hpages, long max_hpages)
+{
+	struct kernel_subpool *spool;
+	unsigned long hpage_size;
+	char opts[128];
+	int len;
+
+	if (!ksys->h || ksys->spool)
+		return -EINVAL;
+
+	spool = calloc(1, sizeof(*spool));
+	if (!spool)
+		return -ENOMEM;
+
+	strcpy(spool->mount_dir, "/tmp/hugetlb_acct_XXXXXX");
+	if (!mkdtemp(spool->mount_dir)) {
+		int err = -errno;
+
+		free(spool);
+		return err;
+	}
+
+	hpage_size = ksys->h->hpage_size;
+	len = snprintf(opts, sizeof(opts), "pagesize=%lu", hpage_size);
+	if (min_hpages != -1)
+		len += snprintf(opts + len, sizeof(opts) - len, ",min_size=%lu",
+				(unsigned long)min_hpages * hpage_size);
+	if (max_hpages != -1)
+		snprintf(opts + len, sizeof(opts) - len, ",size=%lu",
+			 (unsigned long)max_hpages * hpage_size);
+
+	if (mount("none", spool->mount_dir, "hugetlbfs", 0, opts) < 0) {
+		int err = -errno;
+
+		rmdir(spool->mount_dir);
+		free(spool);
+		return err;
+	}
+
+	spool->mounted = true;
+	ksys->spool = spool;
+	return 0;
+}
+
+int kernel_umount_subpool(struct kernel_system_state *ksys)
+{
+	struct kernel_subpool *spool = ksys->spool;
+
+	if (!spool)
+		return 0;
+
+	if (spool->mounted) {
+		if (umount(spool->mount_dir) < 0)
+			return -errno;
+		rmdir(spool->mount_dir);
+		spool->mounted = false;
+	}
+
+	ksys->spool = NULL;
+	free(spool);
+	return 0;
+}
+
+int kernel_create_resv_map(struct kernel_system_state *ksys)
+{
+	struct kernel_resv_map *rm;
+
+	if (!ksys->spool || !ksys->spool->mounted || ksys->rm)
+		return -EINVAL;
+
+	rm = calloc(1, sizeof(*rm));
+	if (!rm)
+		return -ENOMEM;
+
+	snprintf(rm->file_path, sizeof(rm->file_path), "%s/testfile",
+		 ksys->spool->mount_dir);
+	rm->fd = open(rm->file_path, O_CREAT | O_RDWR, 0600);
+	if (rm->fd < 0) {
+		int err = -errno;
+
+		free(rm);
+		return err;
+	}
+
+	rm->mapped_addr = MAP_FAILED;
+	ksys->rm = rm;
+	return 0;
+}
+
+int kernel_destroy_resv_map(struct kernel_system_state *ksys)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+	int err = 0;
+
+	if (!rm)
+		return -EINVAL;
+
+	if (rm->mapped_addr != MAP_FAILED) {
+		if (munmap(rm->mapped_addr, rm->mapped_size) < 0)
+			err = -errno;
+		rm->mapped_addr = MAP_FAILED;
+		rm->mapped_size = 0;
+	}
+
+	if (rm->file_path[0]) {
+		if (unlink(rm->file_path) < 0 && !err)
+			err = -errno;
+		rm->file_path[0] = '\0';
+	}
+
+	if (rm->fd >= 0) {
+		if (close(rm->fd) < 0 && !err)
+			err = -errno;
+		rm->fd = -1;
+	}
+
+	ksys->rm = NULL;
+	free(rm);
+	return err;
+}
+
+int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+	size_t new_size;
+	void *addr;
+
+	if (!ksys->h || !rm || rm->fd < 0 || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	new_size = rm->mapped_size + (size_t)nr_pages * ksys->h->hpage_size;
+	addr = mmap(NULL, new_size, PROT_READ | PROT_WRITE, MAP_SHARED,
+		    rm->fd, 0);
+	if (addr == MAP_FAILED)
+		return -errno;
+
+	if (rm->mapped_addr != MAP_FAILED)
+		munmap(rm->mapped_addr, rm->mapped_size);
+
+	rm->mapped_addr = addr;
+	rm->mapped_size = new_size;
+	return 0;
+}
+
+int kernel_unreserve_pages(struct kernel_system_state *ksys, long nr_pages)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+	size_t drop_size;
+	size_t new_size;
+
+	if (!ksys->h || !rm || rm->fd < 0 || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	drop_size = (size_t)nr_pages * ksys->h->hpage_size;
+	if (drop_size > rm->mapped_size)
+		return -EINVAL;
+
+	new_size = rm->mapped_size - drop_size;
+	if (ftruncate(rm->fd, (off_t)new_size) < 0)
+		return -errno;
+
+	if (rm->mapped_addr != MAP_FAILED && rm->mapped_size > new_size) {
+		if (munmap((char *)rm->mapped_addr + new_size,
+			   rm->mapped_size - new_size) < 0)
+			return -errno;
+		rm->mapped_size = new_size;
+		if (!new_size)
+			rm->mapped_addr = MAP_FAILED;
+	}
+
+	return 0;
+}
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
new file mode 100644
index 0000000000000..9a825bbddca81
--- /dev/null
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
@@ -0,0 +1,49 @@
+/* SPDX-License-Identifier: GPL-2.0 */
+#ifndef _HUGETLB_ACCOUNTING_KERNEL_H
+#define _HUGETLB_ACCOUNTING_KERNEL_H
+
+#include <stdbool.h>
+#include <stddef.h>
+
+struct kernel_subpool {
+	char mount_dir[64];
+	bool mounted;
+};
+
+struct kernel_resv_map {
+	char file_path[128];
+	size_t mapped_size;
+	void *mapped_addr;
+	int fd;
+};
+
+struct kernel_hstate {
+	unsigned long hpage_size;
+};
+
+struct kernel_system_state {
+	struct kernel_resv_map *rm;
+	struct kernel_subpool *spool;
+	struct kernel_hstate *h;
+};
+
+int read_hugetlb_sysfs(unsigned long hpage_size, const char *attr,
+		       unsigned long *val);
+int write_hugetlb_sysfs(unsigned long hpage_size, const char *attr,
+			unsigned long val);
+
+int kernel_init_system_state(struct kernel_system_state *ksys,
+			     unsigned long hpage_size, long nr_hugepages);
+void kernel_cleanup_system_state(struct kernel_system_state *ksys);
+
+int kernel_mount_subpool(struct kernel_system_state *ksys,
+			 long min_hpages, long max_hpages);
+int kernel_umount_subpool(struct kernel_system_state *ksys);
+
+int kernel_create_resv_map(struct kernel_system_state *ksys);
+int kernel_destroy_resv_map(struct kernel_system_state *ksys);
+
+int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages);
+int kernel_unreserve_pages(struct kernel_system_state *ksys, long nr_pages);
+
+#endif /* _HUGETLB_ACCOUNTING_KERNEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_model.h b/tools/testing/selftests/mm/hugetlb_accounting_model.h
new file mode 100644
index 0000000000000..8cf8c72d7bac4
--- /dev/null
+++ b/tools/testing/selftests/mm/hugetlb_accounting_model.h
@@ -0,0 +1,333 @@
+/* SPDX-License-Identifier: GPL-2.0 */
+/*
+ * Pure-userspace reference model and actions for HugeTLB reservation
+ * accounting across a single hstate, subpool, and reservation map.
+ *
+ * Accounting model: free hugepages are partitioned into availability buckets:
+ *
+ *   nr_hugepages  (physical hugepages in this hstate)
+ *   `-- free_hugepages  (unallocated folios on hugepage_freelists)
+ *       |-- system_available   (unclaimed)
+ *       |-- subpool.available  (promised to subpool's min_size)
+ *       `-- resv_map.available (promised to mapping)
+ *
+ * Global resv_hugepages exposed via sysfs is the promised portion of
+ * free_hugepages:
+ *
+ *   resv_hugepages = free_hugepages - system_available
+ *                  = subpool.available + resv_map.available
+ */
+#ifndef _HUGETLB_ACCOUNTING_MODEL_H
+#define _HUGETLB_ACCOUNTING_MODEL_H
+
+#include <errno.h>
+#include <linux/kernel.h>
+#include <stdbool.h>
+#include <stddef.h>
+#include <stdlib.h>
+#include <string.h>
+
+#include "kselftest_harness.h"
+
+struct model_subpool {
+	long min_hpages;
+	long max_hpages;
+	/* Unused min_size reserve held by this subpool (spool->rsv_hpages). */
+	long available;
+	/* Total reservations currently used from this subpool (spool->used_hpages). */
+	long used;
+};
+
+struct model_resv_map {
+	/* Unconsumed reservations currently held by this mapping/file. */
+	long available;
+};
+
+struct model_hstate {
+	/* Unclaimed free hugepages not promised to any subpool or resv_map. */
+	long system_available;
+	/* Total physical hugepages in this hstate (h->nr_huge_pages). */
+	long nr_hugepages;
+};
+
+struct model_system_state {
+	struct model_resv_map *rm;
+	struct model_subpool *spool;
+	struct model_hstate *h;
+};
+
+static inline long subpool_min_floor(const struct model_subpool *spool)
+{
+	return spool && spool->min_hpages > 0 ? spool->min_hpages : 0;
+}
+
+static inline long model_resv_hugepages(const struct model_system_state *sys)
+{
+	long subpool_avail = sys->spool ? sys->spool->available : 0;
+	long resv_map_avail = sys->rm ? sys->rm->available : 0;
+
+	return subpool_avail + resv_map_avail;
+}
+
+static inline long model_free_hugepages(const struct model_system_state *sys)
+{
+	return sys->h->system_available + model_resv_hugepages(sys);
+}
+
+static inline void assert_model_invariants(struct __test_metadata *_metadata,
+					   const struct model_system_state *sys)
+{
+	long subpool_avail = sys->spool ? sys->spool->available : 0;
+	long resv_map_avail = sys->rm ? sys->rm->available : 0;
+	long total_resv = subpool_avail + resv_map_avail;
+	const struct model_hstate *h = sys->h;
+	long subpool_used;
+	long total_free;
+
+	ASSERT_GE(h->nr_hugepages, 0L);
+	ASSERT_GE(h->system_available, 0L);
+
+	/* Core tree conservation law */
+	total_free = sys->h->system_available + total_resv;
+	ASSERT_EQ(total_free, h->nr_hugepages);
+	ASSERT_LE(total_resv, total_free);
+
+	if (sys->spool) {
+		const struct model_subpool *spool = sys->spool;
+		long floor = subpool_min_floor(spool);
+
+		ASSERT_GE(spool->available, 0L);
+		ASSERT_GE(spool->used, 0L);
+
+		ASSERT_EQ(spool->available, max(floor - spool->used, 0L));
+
+		if (spool->max_hpages != -1)
+			ASSERT_LE(spool->used, spool->max_hpages);
+	}
+
+	if (sys->rm)
+		ASSERT_GE(sys->rm->available, 0L);
+
+	subpool_used = sys->spool ? sys->spool->used : 0;
+	ASSERT_LE(subpool_used, resv_map_avail);
+}
+
+#define ASSERT_MODEL_INVARIANTS(sys) \
+	assert_model_invariants(_metadata, sys)
+
+/* Pull @nr pages of availability from hstate. */
+static inline int hstate_take_availability(struct model_hstate *h, long nr)
+{
+	if (nr == 0)
+		return 0;
+
+	if (nr > h->system_available)
+		return -ENOMEM;
+
+	h->system_available -= nr;
+	return 0;
+}
+
+/* Return @nr pages of availability to hstate. */
+static inline void hstate_return_availability(struct model_hstate *h, long nr)
+{
+	if (nr <= 0)
+		return;
+
+	h->system_available += nr;
+}
+
+/*
+ * Return @nr pages of availability upward from a mapping: refill
+ * spool->available up to (min_hpages - used), and return any remainder to
+ * hstate.
+ */
+static inline void subpool_return_availability(struct model_hstate *h,
+					       struct model_subpool *spool,
+					       long nr)
+{
+	long to_spool = 0;
+
+	if (nr <= 0)
+		return;
+
+	if (spool && spool->min_hpages > 0 && spool->used < spool->min_hpages) {
+		long limit = spool->min_hpages - spool->used;
+
+		to_spool = min(nr, limit - spool->available);
+		spool->available += to_spool;
+	}
+
+	hstate_return_availability(h, nr - to_spool);
+}
+
+/*
+ * Mirrors initial hugepage pool setup (boot hugepages= or writing
+ * sysfs nr_hugepages before any subpools or mappings exist).
+ */
+static inline void init_hstate(struct model_hstate *h, long nr_hugepages)
+{
+	h->nr_hugepages = nr_hugepages;
+	h->system_available = nr_hugepages;
+}
+
+static inline int model_init_system_state(struct model_system_state *sys,
+					  long nr_hugepages)
+{
+	memset(sys, 0, sizeof(*sys));
+	sys->h = calloc(1, sizeof(*sys->h));
+	if (!sys->h)
+		return -ENOMEM;
+
+	init_hstate(sys->h, nr_hugepages);
+	return 0;
+}
+
+/* Mirrors mount -t hugetlbfs -o min_size=...,size=... */
+static inline int action_create_subpool(struct model_system_state *sys,
+					long min_hpages, long max_hpages)
+{
+	struct model_subpool *spool;
+	long floor;
+	int err;
+
+	if (min_hpages == -1 && max_hpages == -1)
+		return 0;
+	if (min_hpages < -1 || max_hpages < -1)
+		return -EINVAL;
+	if (min_hpages != -1 && max_hpages != -1 && min_hpages > max_hpages)
+		return -EINVAL;
+	if (sys->spool)
+		return -ENOSPC;
+
+	floor = min_hpages > 0 ? min_hpages : 0;
+	err = hstate_take_availability(sys->h, floor);
+	if (err)
+		return err;
+
+	spool = calloc(1, sizeof(*spool));
+	if (!spool) {
+		hstate_return_availability(sys->h, floor);
+		return -ENOMEM;
+	}
+
+	*spool = (struct model_subpool){
+		.min_hpages = min_hpages,
+		.max_hpages = max_hpages,
+		.available = floor,
+	};
+	sys->spool = spool;
+
+	return 0;
+}
+
+/* Mirrors unmounting. */
+static inline int action_remove_subpool(struct model_system_state *sys)
+{
+	struct model_subpool *spool = sys->spool;
+	long release;
+
+	if (!spool)
+		return 0;
+
+	if (spool->used > 0)
+		return -EBUSY;
+
+	sys->spool = NULL;
+	release = spool->available;
+	free(spool);
+	hstate_return_availability(sys->h, release);
+
+	return 0;
+}
+
+/* Mirrors opening a hugetlbfs file or creating a resv_map in VMA. */
+static inline int action_create_resv_map(struct model_system_state *sys)
+{
+	struct model_resv_map *rm;
+
+	if (sys->rm)
+		return -ENOSPC;
+
+	rm = calloc(1, sizeof(*rm));
+	if (!rm)
+		return -ENOMEM;
+
+	sys->rm = rm;
+	return 0;
+}
+
+/* Mirrors evict_inode() or hugetlb_vm_op_close() releasing reservations. */
+static inline int action_destroy_resv_map(struct model_system_state *sys)
+{
+	struct model_subpool *spool = sys->spool;
+	struct model_resv_map *rm = sys->rm;
+	long unconsumed_resv;
+
+	if (!rm)
+		return -EINVAL;
+
+	sys->rm = NULL;
+	unconsumed_resv = rm->available;
+	if (spool)
+		spool->used -= unconsumed_resv;
+	free(rm);
+
+	subpool_return_availability(sys->h, spool, unconsumed_resv);
+
+	return 0;
+}
+
+/* Mirrors mmap() reserving @nr_pages into @sys->rm (hugetlb_reserve_pages). */
+static inline int action_reserve_pages(struct model_system_state *sys,
+				       long nr_pages)
+{
+	struct model_subpool *spool = sys->spool;
+	struct model_resv_map *rm = sys->rm;
+	long from_spool = 0;
+	long from_system;
+	int err;
+
+	if (!rm || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	if (spool)
+		from_spool = min(nr_pages, spool->available);
+	from_system = nr_pages - from_spool;
+
+	err = hstate_take_availability(sys->h, from_system);
+	if (err)
+		return err;
+
+	if (spool) {
+		spool->available -= from_spool;
+		spool->used += nr_pages;
+	}
+	rm->available += nr_pages;
+
+	return 0;
+}
+
+/* Mirrors partial/full ftruncate() unreserving unfaulted slots. */
+static inline int action_unreserve_pages(struct model_system_state *sys,
+					 long nr_pages)
+{
+	struct model_subpool *spool = sys->spool;
+	struct model_resv_map *rm = sys->rm;
+
+	if (!rm || nr_pages < 0 || nr_pages > rm->available)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	rm->available -= nr_pages;
+	if (spool)
+		spool->used -= nr_pages;
+	subpool_return_availability(sys->h, spool, nr_pages);
+
+	return 0;
+}
+
+#endif /* _HUGETLB_ACCOUNTING_MODEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
new file mode 100644
index 0000000000000..5b07ed9addd39
--- /dev/null
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -0,0 +1,226 @@
+// SPDX-License-Identifier: GPL-2.0
+/*
+ * Usage-flow tests for HugeTLB reservation and allocation accounting,
+ * matching real kernel userspace-visible counters against the reference
+ * model in hugetlb_accounting_model.h.
+ */
+#define _GNU_SOURCE
+#include <errno.h>
+#include <linux/magic.h>
+#include <mm/hugepage_settings.h>
+#include <stdbool.h>
+#include <stddef.h>
+#include <stdlib.h>
+#include <string.h>
+#include <sys/stat.h>
+#include <sys/vfs.h>
+#include <unistd.h>
+
+#include "kselftest_harness.h"
+#include "hugetlb_accounting_kernel.h"
+#include "hugetlb_accounting_model.h"
+
+#define TEST_NR_HUGEPAGES 6L
+
+FIXTURE(accounting)
+{
+	struct kernel_system_state ksys;
+	struct model_system_state sys;
+	unsigned long orig_nr_hugepages;
+	unsigned long orig_overcommit;
+	unsigned long hpage_size;
+	bool settings_saved;
+};
+
+FIXTURE_VARIANT(accounting)
+{
+	long min_hpages;
+	long max_hpages;
+};
+
+FIXTURE_VARIANT_ADD(accounting, no_subpool)
+{
+	.min_hpages = -1,
+	.max_hpages = -1,
+};
+
+FIXTURE_VARIANT_ADD(accounting, min_zero)
+{
+	.min_hpages = 0,
+	.max_hpages = -1,
+};
+
+FIXTURE_VARIANT_ADD(accounting, min_only)
+{
+	.min_hpages = 2,
+	.max_hpages = -1,
+};
+
+FIXTURE_VARIANT_ADD(accounting, max_only)
+{
+	.min_hpages = -1,
+	.max_hpages = 4,
+};
+
+FIXTURE_VARIANT_ADD(accounting, min_and_max)
+{
+	.min_hpages = 2,
+	.max_hpages = 4,
+};
+
+static void assert_kernel_matches_model(struct __test_metadata *_metadata,
+					const struct kernel_system_state *ksys,
+					const struct model_system_state *sys)
+{
+	unsigned long hpage_size = ksys->h->hpage_size;
+	unsigned long free_pages = hugetlb_free_pages(hpage_size);
+	unsigned long resv = hugetlb_nr_resv_pages(hpage_size);
+	unsigned long nr = hugetlb_nr_pages(hpage_size);
+	unsigned long surplus;
+
+	ASSERT_MODEL_INVARIANTS(sys);
+
+	ASSERT_EQ(read_hugetlb_sysfs(hpage_size, "surplus_hugepages",
+				     &surplus), 0);
+	ASSERT_EQ(nr, (unsigned long)sys->h->nr_hugepages);
+	ASSERT_EQ(free_pages, (unsigned long)model_free_hugepages(sys));
+	ASSERT_EQ(resv, (unsigned long)model_resv_hugepages(sys));
+	ASSERT_EQ(surplus, 0UL);
+	ASSERT_EQ(free_pages - resv, (unsigned long)sys->h->system_available);
+
+	if (ksys->spool && ksys->spool->mounted) {
+		const struct model_subpool *spool = sys->spool;
+		struct statfs sfs;
+
+		ASSERT_EQ(statfs(ksys->spool->mount_dir, &sfs), 0);
+		ASSERT_EQ((unsigned long)sfs.f_type,
+			  (unsigned long)HUGETLBFS_MAGIC);
+		ASSERT_EQ((unsigned long)sfs.f_bsize, hpage_size);
+
+		if (!spool) {
+			ASSERT_EQ(sfs.f_blocks, (fsblkcnt_t)0);
+			ASSERT_EQ(sfs.f_bfree, (fsblkcnt_t)0);
+			ASSERT_EQ(sfs.f_bavail, (fsblkcnt_t)0);
+		} else if (spool->max_hpages != -1) {
+			fsblkcnt_t expected_free =
+				(fsblkcnt_t)(spool->max_hpages - spool->used);
+
+			ASSERT_EQ(sfs.f_blocks, (fsblkcnt_t)spool->max_hpages);
+			ASSERT_EQ(sfs.f_bfree, expected_free);
+			ASSERT_EQ(sfs.f_bavail, expected_free);
+		} else {
+			ASSERT_EQ(sfs.f_blocks, (fsblkcnt_t)-1);
+			ASSERT_EQ(sfs.f_bfree, (fsblkcnt_t)-1);
+			ASSERT_EQ(sfs.f_bavail, (fsblkcnt_t)-1);
+		}
+	}
+
+	if (ksys->rm && ksys->rm->fd >= 0 && sys->rm) {
+		struct stat st;
+
+		ASSERT_EQ(fstat(ksys->rm->fd, &st), 0);
+		ASSERT_EQ(st.st_size,
+			  (off_t)(sys->rm->available * hpage_size));
+		ASSERT_EQ(st.st_blocks, (blkcnt_t)0);
+	}
+}
+
+#define ASSERT_KERNEL_MATCHES_MODEL() \
+	assert_kernel_matches_model(_metadata, &self->ksys, &self->sys)
+
+FIXTURE_SETUP(accounting)
+{
+	int ret;
+
+	memset(self, 0, sizeof(*self));
+
+	if (geteuid() != 0)
+		SKIP(return,
+		     "Requires root to configure HugeTLB and mount hugetlbfs");
+
+	self->hpage_size = default_huge_page_size();
+	if (!self->hpage_size)
+		SKIP(return, "HugeTLB not available");
+
+	self->orig_nr_hugepages = hugetlb_nr_pages(self->hpage_size);
+	ASSERT_EQ(read_hugetlb_sysfs(self->hpage_size,
+				     "nr_overcommit_hugepages",
+				     &self->orig_overcommit), 0);
+	self->settings_saved = true;
+
+	ret = kernel_init_system_state(&self->ksys, self->hpage_size,
+				       TEST_NR_HUGEPAGES);
+	if (ret == -EBUSY)
+		SKIP(return, "Could not obtain clean %ld-page HugeTLB pool",
+		     TEST_NR_HUGEPAGES);
+	ASSERT_EQ(ret, 0);
+
+	ASSERT_EQ(model_init_system_state(&self->sys, TEST_NR_HUGEPAGES), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+}
+
+FIXTURE_TEARDOWN(accounting)
+{
+	bool has_pool = self->ksys.h;
+
+	EXPECT_EQ(self->sys.spool, NULL);
+	EXPECT_EQ(self->ksys.spool, NULL);
+	EXPECT_EQ(self->ksys.rm, NULL);
+
+	kernel_cleanup_system_state(&self->ksys);
+
+	if (self->sys.h) {
+		EXPECT_EQ(model_resv_hugepages(&self->sys), 0L);
+		EXPECT_EQ(model_free_hugepages(&self->sys), TEST_NR_HUGEPAGES);
+		free(self->sys.h);
+	}
+
+	if (has_pool) {
+		EXPECT_EQ(hugetlb_nr_resv_pages(self->hpage_size), 0UL);
+		EXPECT_EQ(hugetlb_free_pages(self->hpage_size),
+			  (unsigned long)TEST_NR_HUGEPAGES);
+	}
+
+	if (self->settings_saved) {
+		write_hugetlb_sysfs(self->hpage_size, "nr_overcommit_hugepages",
+				    self->orig_overcommit);
+		hugetlb_set_nr_pages(self->hpage_size, self->orig_nr_hugepages);
+	}
+}
+
+/*
+ * Basic reservation lifecycle across all subpool variants: reserve within
+ * min_size, full unreserve back to zero, and mapping/subpool teardown.
+ */
+TEST_F(accounting, reserve_and_unreserve)
+{
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_create_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_create_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Reserve 1 page (within min_size floor when min_hpages == 2). */
+	ASSERT_EQ(kernel_reserve_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_reserve_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Full unreserve back to 0 refills the subpool floor cleanly. */
+	ASSERT_EQ(kernel_unreserve_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_unreserve_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_destroy_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_destroy_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_umount_subpool(&self->ksys), 0);
+	ASSERT_EQ(action_remove_subpool(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+}
+
+TEST_HARNESS_MAIN
diff --git a/tools/testing/selftests/mm/run_vmtests.sh b/tools/testing/selftests/mm/run_vmtests.sh
index a1b45a3dedaee..a93bde966db7a 100755
--- a/tools/testing/selftests/mm/run_vmtests.sh
+++ b/tools/testing/selftests/mm/run_vmtests.sh
@@ -258,6 +258,7 @@ CATEGORY="hugetlb" run_test ./hugetlb-shm
 CATEGORY="hugetlb" run_test ./hugetlb-mremap
 CATEGORY="hugetlb" run_test ./hugetlb-madvise
 CATEGORY="hugetlb" run_test ./hugetlb_dio
+CATEGORY="hugetlb" run_test ./hugetlb_accounting_test
 CATEGORY="hugetlb" run_test ./hugetlb_fault_after_madv
 CATEGORY="hugetlb" run_test ./hugetlb_madv_vs_map
 

-- 
2.56.1.987.g2ec0ab4260-goog

