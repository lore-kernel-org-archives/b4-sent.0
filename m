From: Miao Tianzhong <3514767322@qq.com>
Subject: [PATCH v2 0/3] kunit: add attribute API tests and fix two
 filtering bugs
Date: Tue, 08 Dec 2026 17:06:00 +0800
Message-Id: <20261208-kunit-attr-v2-v2-0-f40884465e4c@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqEMAxA4atI1gZqwN+rDC5qTTUKnaGtIoh3t
 6PLb/HeCYG9cIAuO8HzLkG+LoHyDMys3cQoYzKQoqog1eC6OYmoY/S4E7ZFZcu61taoFlLz82z
 leH6f/nXYhoVN/E/gum7DSulTcQAAAA==
X-Change-ID: 20261208-kunit-attr-v2-916f577afc09
To: David Gow <david@davidgow.net>, 
 Brendan Higgins <brendan.higgins@linux.dev>
Cc: linux-kselftest@vger.kernel.org, Shuah Khan <skhan@linuxfoundation.org>, 
 kunit-dev@googlegroups.com, Aveline Noir <jm5905938@gmail.com>, 
 Rae Moar <raemoar63@gmail.com>, linux-kernel@vger.kernel.org, 
 Miao Tianzhong <3514767322@qq.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796720760; l=3484;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=3q2rKKkJQuHf6OGXiOFQaVQdjQn95F9Ui0LmGmcrVJo=;
 b=/NQpqgOOMSZOD/zjKqLQp+SlSYgSYl9ELqo9uwoulmbCP9muZfv3vnu5Fbxg3g9qXlJXxL5Im
 iBt4QpPFZwlCZjiMr6KakOvyOIz2dQnjzCmzZYLzgrWsF3CzS7gCvan
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two bugs in the test attribute API and adds unit tests
for it.

Patch 1 fixes parsing of the kunit.filter= list when it ends with a
comma, e.g. "kunit.filter=speed=slow,".  kunit_get_filter_count()
counted the empty last segment as an extra filter, and
kunit_next_attr_filter() then left the cursor at the start of the string
instead of ending the list, so the same filter got parsed and applied
twice.  Empty segments are skipped now, and the executor stops parsing
on the first error.  It also rejects a list that the parser did not
fully consume, like "kunit.filter=speed=slow,,", and a non-empty list
that has no filter in it.

Patch 2 fixes a NULL dereference when filtering on the module attribute.
kunit_filter_attr_tests() looks at the attribute of the test, the suite
and the default value.  A test case without a module_name gives a NULL
value, and attr_string_filter() passed it to strcmp().  The handshake
tests and the Rust KUnit tests in the tree leave module_name unset, so a
kernel with those tests built in panics when it is booted with
kunit.filter=module=<name>.

Patch 3 adds lib/kunit/attributes_test.c.  It tests filter parsing,
including the error paths and the trailing comma case, and the speed,
module and is_init attributes, including the fallback from the test case
to the suite to the default value.  It also adds a regression test for a
malformed filter list to executor_test.c.  The executor tests already
cover the integration path through kunit_filter_suites(), so this adds
the missing unit level coverage.

Tested with:

  $ ./tools/testing/kunit/kunit.py run --kunitconfig=lib/kunit
  ...
  Testing complete. Ran 134 tests: passed: 127, skipped: 7

Both patches and the tests are clean with checkpatch --strict.  Without
patch 1 the four regression tests fail, and without patch 2 the module
name tests panic.

Thanks to Aveline Noir for the review and for testing patch 2.

This is my first series for KUnit, so please tell me if anything here
does not follow the usual conventions. :)

v2:
 - Fix the parameter name: it is kunit.filter=, not kunit.filter_attr=.
 - Stop parsing the filter list on the first error, so that a list like
   "kunit.filter=speed,=" cannot pass a NULL cursor to
   kunit_next_attr_filter().
 - Reject a list that the parser did not fully consume, e.g.
   "kunit.filter=speed=slow,,".
 - Drop Cc: stable from patch 1; applying the same filter twice is
   harmless.
 - Mention the handshake and Rust KUnit tests in patch 2 and add the
   Reviewed-by and Tested-by tags.
 - Use hweight32() instead of a private helper, give the parameterized
   tests unique descriptions, and drop the print smoke test.
 - Add a regression test for a malformed filter list to executor_test.c.

---
Miao Tianzhong (3):
      kunit: fix filter list parsing with a trailing comma
      kunit: fix NULL pointer dereference when filtering on module
      kunit: add tests for the test attribute API

 lib/kunit/Makefile          |   1 +
 lib/kunit/attributes.c      |  27 ++-
 lib/kunit/attributes_test.c | 449 ++++++++++++++++++++++++++++++++++++++++++++
 lib/kunit/executor.c        |  20 +-
 lib/kunit/executor_test.c   |  55 ++++++
 5 files changed, 544 insertions(+), 8 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261208-kunit-attr-v2-916f577afc09

Best regards,
--  
Miao Tianzhong <3514767322@qq.com>

