#import "Calculator.h"
#import <math.h>
#import <stdlib.h>

// A small arithmetic grammar. No scripts, object lookups or arbitrary function calls.
enum { MaxInput = 512, MaxDepth = 64 };
typedef struct {
    unichar text[MaxInput + 1];
    NSUInteger pos;
    BOOL operation, invalid;
    NSString *__unsafe_unretained problem; // Only constant strings.
} Parser;

static unichar Peek(Parser *p) {
    while (p->text[p->pos] == ' ' || p->text[p->pos] == '\t' || p->text[p->pos] == '\n')
        p->pos++;
    return p->text[p->pos];
}

static BOOL Take(Parser *p, unichar c) {
    if (Peek(p) != c)
        return NO;
    p->pos++;
    return YES;
}

static BOOL Digit(unichar c) {
    return c >= '0' && c <= '9';
}

static double Check(Parser *p, double value) {
    if (!isfinite(value) && !p->problem)
        p->problem = isnan(value) ? @"No real result" : @"Number out of range";
    return value;
}

static double Number(Parser *p) {
    NSUInteger start = p->pos;
    while (Digit(p->text[p->pos]))
        p->pos++;
    if (p->text[p->pos] == '.') {
        p->pos++;
        while (Digit(p->text[p->pos]))
            p->pos++;
    }
    if (p->pos == start || (p->pos == start + 1 && p->text[start] == '.')) {
        p->invalid = YES;
        return 0;
    }
    if (p->text[p->pos] == 'e') {
        p->pos++;
        if (p->text[p->pos] == '+' || p->text[p->pos] == '-')
            p->pos++;
        if (!Digit(p->text[p->pos]))
            p->invalid = YES;
        while (Digit(p->text[p->pos]))
            p->pos++;
    }
    char literal[MaxInput + 1];
    for (NSUInteger i = start; i < p->pos; i++)
        literal[i - start] = (char)p->text[i];
    literal[p->pos - start] = 0;
    errno = 0;
    double value = strtod(literal, NULL);
    if (errno == ERANGE)
        p->problem = @"Number out of range";
    return Check(p, value);
}

static double Sum(Parser *p, int depth);
static double SignedPower(Parser *p, int depth);

static int Superscript(unichar c) {
    if (c == u'¹')
        return 1;
    if (c == u'²')
        return 2;
    if (c == u'³')
        return 3;
    if (c == u'⁰')
        return 0;
    if (c >= u'⁴' && c <= u'⁹')
        return c - u'⁰';
    return -1;
}

static double Primary(Parser *p, int depth) {
    if (depth > MaxDepth) {
        p->invalid = YES;
        return 0;
    }
    double value;
    if (Take(p, '(')) {
        value = Sum(p, depth + 1);
        if (!Take(p, ')'))
            p->invalid = YES;
    } else if (Take(p, u'√')) {
        p->operation = YES;
        value = Primary(p, depth + 1);
        if (value < 0)
            p->problem = @"No real square root of a negative number";
        value = Check(p, sqrt(value));
    } else if (Take(p, u'π')) {
        p->operation = YES;
        value = M_PI;
    } else {
        value = Number(p);
    }
    while (!p->invalid) {
        if (Take(p, '%')) {
            p->operation = YES;
            value /= 100;
        } else if (Superscript(Peek(p)) >= 0 || Peek(p) == u'⁻') {
            p->operation = YES;
            BOOL negative = Take(p, u'⁻');
            if (Superscript(Peek(p)) < 0) {
                p->invalid = YES;
                break;
            }
            double exponent = 0;
            while (Superscript(p->text[p->pos]) >= 0)
                exponent = exponent * 10 + Superscript(p->text[p->pos++]);
            if (!isfinite(exponent))
                p->problem = @"Number out of range";
            value = Check(p, pow(value, negative ? -exponent : exponent));
        } else
            break;
    }
    return value;
}

// Powers associate to the right and bind more tightly than a leading minus.
static double SignedPower(Parser *p, int depth) {
    if (depth > MaxDepth) {
        p->invalid = YES;
        return 0;
    }
    if (Take(p, '-'))
        return -SignedPower(p, depth + 1);
    if (Take(p, '+'))
        return SignedPower(p, depth + 1);
    double value = Primary(p, depth);
    if (!p->invalid && Take(p, '^')) {
        p->operation = YES;
        double exponent = SignedPower(p, depth + 1);
        value = Check(p, pow(value, exponent));
    }
    return value;
}

static double Product(Parser *p, int depth) {
    double value = SignedPower(p, depth);
    while (!p->invalid) {
        BOOL divide = Take(p, '/');
        if (!divide && !Take(p, '*') && Peek(p) != '(' && Peek(p) != u'√' && Peek(p) != u'π')
            break;
        p->operation = YES;
        double rhs = SignedPower(p, depth);
        if (divide && rhs == 0) {
            if (!p->problem)
                p->problem = @"Can’t divide by zero";
        } else
            value = Check(p, divide ? value / rhs : value * rhs);
    }
    return value;
}

static double Sum(Parser *p, int depth) {
    double value = Product(p, depth);
    while (!p->invalid) {
        BOOL minus = Take(p, '-');
        if (!minus && !Take(p, '+'))
            break;
        p->operation = YES;
        double rhs = Product(p, depth);
        value = Check(p, minus ? value - rhs : value + rhs);
    }
    return value;
}

NSString *HaloCalculate(NSString *query, NSString **message) {
    if (message)
        *message = nil;
    if (!query.length || query.length > MaxInput)
        return nil;
    unichar first = [query characterAtIndex:0];
    if (!Digit(first) && ![@".(=+-−√πsSpP" containsString:[query substringToIndex:1]])
        return nil;
    NSMutableString *s = [query.lowercaseString mutableCopy];
    if ([s hasPrefix:@"s"] && ![s hasPrefix:@"sqrt"] && ![s hasPrefix:@"square root"])
        return nil;
    if ([s hasPrefix:@"p"] && ![s hasPrefix:@"pi"])
        return nil;
    static NSDictionary *substitutions;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        substitutions = @{
            @"square root of" : @"√",
            @"squared" : @"²",
            @"sqrt" : @"√",
            @"pi" : @"π",
            @"×" : @"*",
            @"x" : @"*",
            @"·" : @"*",
            @"÷" : @"/",
            @"−" : @"-",
            @"\\*" : @"*"
        };
    });
    [s replaceOccurrencesOfString:@"**" withString:@"^" options:0 range:NSMakeRange(0, s.length)];
    for (NSString *key in substitutions)
        [s replaceOccurrencesOfString:key
                           withString:substitutions[key]
                              options:0
                                range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"square root" withString:@"√" options:0 range:NSMakeRange(0, s.length)];
    if (s.length > MaxInput)
        return nil;
    Parser p = {0};
    [s getCharacters:p.text range:NSMakeRange(0, s.length)];
    p.operation = Take(&p, '=');
    double answer = Sum(&p, 0);
    if (Take(&p, '='))
        p.operation = YES;
    if (!p.operation || p.pos != s.length)
        return nil;
    if (p.invalid || p.problem) {
        if (message)
            *message = p.invalid ? @"Complete the expression" : p.problem;
        return nil;
    }
    if (answer == 0)
        return @"0";
    if (trunc(answer) == answer && fabs(answer) < 0x1p53)
        return [NSString stringWithFormat:@"%.0f", answer];
    return [NSString stringWithFormat:@"%.15g", answer];
}
