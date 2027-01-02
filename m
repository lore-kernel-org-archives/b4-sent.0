From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 07:04:36 -0500
Subject: [PATCH v2 1/2] selftests/mm: gup_longterm: unmap VMA on unknown fs
 in io_uring test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-cat5-gup-longterm-l1-v2-1-6ad494545f7c@mailum.com>
References: <20270102-cat5-gup-longterm-l1-v2-0-6ad494545f7c@mailum.com>
In-Reply-To: <20270102-cat5-gup-longterm-l1-v2-0-6ad494545f7c@mailum.com>
To: David Hildenbrand <david@kernel.org>, 
 John Hubbard <jhubbard@nvidia.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798891541; l=930;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=pm1sdvHnVNCEAMzORUCqBjUWQMaMgjVx5ClFL8Fd0Nw=;
 b=bbEiwetGFhJ63P43+sSIWz0EVuh+ehawweKfV+lEZCa80zPIPi6Gsl9E7XwPlsKxCLND2Ivqp
 HD0Qf5ywktjBsMXon7+SQgVVFlUCFc+7WNraXRBg2WOo483C6rwKzWS
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Break out of TEST_TYPE_IOURING instead of jumping straight to report
when skipping an unknown filesystem so mem gets unmapped.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 tools/testing/selftests/mm/gup_longterm.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/tools/testing/selftests/mm/gup_longterm.c b/tools/testing/selftests/mm/gup_longterm.c
index c9d8b44912638834e70cfaa0e4d46a4648701268..50164e3d036717df1e86b55fcd4fbc2c03217eb5 100644
--- a/tools/testing/selftests/mm/gup_longterm.c
+++ b/tools/testing/selftests/mm/gup_longterm.c
@@ -235,7 +235,7 @@ static void do_test(int fd, size_t size, enum test_type type, bool shared)
 		if (shared && fs_is_unknown(fs_type)) {
 			ksft_print_msg("Unknown filesystem\n");
 			result = KSFT_SKIP;
-			goto report;
+			break;
 		}
 		should_work = !shared ||
 			      fs_supports_writable_longterm_pinning(fs_type);

-- 
2.47.3

