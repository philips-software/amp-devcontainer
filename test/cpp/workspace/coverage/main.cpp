#include "decision.hpp"

#include <string_view>

// The mode selects the input vectors for decide(): "single" exercises one outcome of the decision,
// "partial" both outcomes but the independent effect of only one condition, "full" the independent
// effect of every condition (MC/DC).
int main(int argc, char** argv)
{
    const std::string_view mode = argc > 1 ? argv[1] : "full";

    int result = decide(true, true, false);

    if (mode != "single")
    {
        result += decide(false, true, false);
    }

    if (mode == "full")
    {
        result += decide(true, false, false) + decide(false, true, true);
    }

    return result >= 0 ? 0 : 1;
}
