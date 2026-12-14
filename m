From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:06 -0800
Subject: [PATCH RFC 05/21] selftests/mm: add subpool reservation OOM
 HugeTLB accounting test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-5-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=3044;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=DavCTMH67FYa4Qg2B4rHE1aSVAo3QfRHbVYcVD/PFn4=;
 b=lymqxinZWHmSdamyKuMBiwQE5BNkQ68nomgDDpJKozhRTJTLt98wDECVWmNu39S/8LzOmNg98
 2bLd/jccFgkCGzyT6slLUqF/Iw89+AHumjULsuK4AgsjKdzHWYOZ7+O
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enforce the configured subpool maximum ceiling during reservation
requests in the reference model and add a test covering reservation
failures against both the subpool ceiling and global availability across
all five subpool variants.

Failed reservation requests must leave global availability, subpool
reserves, and subpool usage unchanged.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 .../selftests/mm/hugetlb_accounting_model.h        |  4 +++
 .../testing/selftests/mm/hugetlb_accounting_test.c | 39 ++++++++++++++++++++++
 2 files changed, 43 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_model.h b/tools/testing/selftests/mm/hugetlb_accounting_model.h
index 8cf8c72d7bac4..6efdb598b2992 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_model.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_model.h
@@ -293,6 +293,10 @@ static inline int action_reserve_pages(struct model_system_state *sys,
 	if (nr_pages == 0)
 		return 0;
 
+	if (spool && spool->max_hpages != -1 &&
+	    nr_pages > spool->max_hpages - spool->used)
+		return -ENOMEM;
+
 	if (spool)
 		from_spool = min(nr_pages, spool->available);
 	from_system = nr_pages - from_spool;
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index 678b500788d90..51ffdbf02cd6e 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -295,4 +295,43 @@ TEST_F(accounting, partial_unreserve)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test reservation OOM. Rollback failing against either the subpool
+ * maximum ceiling or global availability should leave all counters intact.
+ */
+TEST_F(accounting, reserve_oom_preserves_state)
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
+	if (variant->max_hpages != -1) {
+		long over_max = variant->max_hpages + 1;
+
+		ASSERT_EQ(kernel_reserve_pages(&self->ksys, over_max), -ENOMEM);
+		ASSERT_EQ(action_reserve_pages(&self->sys, over_max), -ENOMEM);
+		ASSERT_KERNEL_MATCHES_MODEL();
+	}
+
+	ASSERT_EQ(kernel_reserve_pages(&self->ksys, TEST_NR_HUGEPAGES + 1),
+		  -ENOMEM);
+	ASSERT_EQ(action_reserve_pages(&self->sys, TEST_NR_HUGEPAGES + 1),
+		  -ENOMEM);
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
 TEST_HARNESS_MAIN

-- 
2.56.1.987.g2ec0ab4260-goog

