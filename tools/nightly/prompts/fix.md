# Lodge nightly: fix the tests

Tonight's work session has ended and the harness ran `tools/run_tests.sh`, which failed. The end of its output is below.

Find the cause and fix it, following CLAUDE.md. A failing test in another system is a finding: fix the code that broke it, unless the behaviour change was intended by approved work, in which case update the test and say so in the report. Never skip, delete or loosen a test, and never raise a debt cap. If you can't make it pass, revert tonight's commit that broke it (`git revert`), and say why in the report.

Run `tools/run_tests.sh` again before you finish, commit, and add a "Test fix" paragraph to the Notes section of tonight's report. Don't push or use `gh`; the harness does that.

Test output:
