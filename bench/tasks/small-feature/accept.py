import sys
sys.path.insert(0, sys.argv[1])
import textstats
assert textstats.word_count("a bb  ccc") == 3
assert textstats.longest_word("a bb ccc dd") == "ccc"
assert textstats.longest_word("one two six") == "one"
assert textstats.longest_word("") == "" and textstats.longest_word("   ") == ""
