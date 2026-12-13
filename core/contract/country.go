package contract

import (
	"slices"
	"strings"
	"unicode"
)

// The country of a route: what "group by country" sorts routes by. The
// user's word (or what the exit check found, see LocalSettings.RouteCountries)
// comes first; otherwise the route's label is read for a flag, a country
// code or a country's name.

// country is a country that routes are commonly sold in, with the names a
// label may give it: English words, and Russian stems (Russian inflects:
// "Польша", "Польши").
type country struct {
	code    string
	english []string // lower case; a name of several words is spaced
	russian []string // lower-case stems
}

var countries = []country{
	{"AE", []string{"uae", "emirates", "dubai"}, []string{"оаэ", "эмират", "дубай"}},
	{"AM", []string{"armenia"}, []string{"армени"}},
	{"AR", []string{"argentina"}, []string{"аргентин"}},
	{"AT", []string{"austria", "vienna"}, []string{"австри", "вена"}},
	{"AU", []string{"australia", "sydney"}, []string{"австрали", "сидне"}},
	{"BE", []string{"belgium", "brussels"}, []string{"бельги", "брюссел"}},
	{"BG", []string{"bulgaria", "sofia"}, []string{"болгари", "софи"}},
	{"BR", []string{"brazil"}, []string{"бразили"}},
	{"BY", []string{"belarus"}, []string{"беларус", "белорус"}},
	{"CA", []string{"canada", "toronto"}, []string{"канад", "торонто"}},
	{"CH", []string{"switzerland", "zurich"}, []string{"швейцари", "цюрих"}},
	{"CL", []string{"chile"}, []string{"чили"}},
	{"CN", []string{"china"}, []string{"китай", "китая"}},
	{"CY", []string{"cyprus"}, []string{"кипр"}},
	{"CZ", []string{"czechia", "czech republic", "prague"}, []string{"чехи", "прага", "праг"}},
	{"DE", []string{"germany", "frankfurt", "berlin", "nuremberg", "falkenstein"}, []string{"германи", "франкфурт", "берлин", "нюрнберг"}},
	{"DK", []string{"denmark", "copenhagen"}, []string{"дани", "копенгаген"}},
	{"EE", []string{"estonia", "tallinn"}, []string{"эстони", "таллин"}},
	{"ES", []string{"spain", "madrid"}, []string{"испани", "мадрид"}},
	{"FI", []string{"finland", "helsinki"}, []string{"финлянди", "хельсинк"}},
	{"FR", []string{"france", "paris"}, []string{"франци", "париж"}},
	{"GB", []string{"united kingdom", "great britain", "britain", "england", "london"}, []string{"великобритани", "британи", "англи", "лондон"}},
	{"GE", []string{"georgia", "tbilisi"}, []string{"грузи", "тбилис"}},
	{"GR", []string{"greece", "athens"}, []string{"греци", "афин"}},
	{"HK", []string{"hong kong", "hongkong"}, []string{"гонконг"}},
	{"HR", []string{"croatia"}, []string{"хорвати"}},
	{"HU", []string{"hungary", "budapest"}, []string{"венгри", "будапешт"}},
	{"ID", []string{"indonesia", "jakarta"}, []string{"индонези", "джакарт"}},
	{"IE", []string{"ireland", "dublin"}, []string{"ирланди", "дублин"}},
	{"IL", []string{"israel", "tel aviv"}, []string{"израил", "тель"}},
	{"IN", []string{"india", "mumbai"}, []string{"инди", "мумба"}},
	{"IS", []string{"iceland", "reykjavik"}, []string{"исланди", "рейкьявик"}},
	{"IT", []string{"italy", "milan", "rome"}, []string{"итали", "милан", "рим"}},
	{"JP", []string{"japan", "tokyo", "osaka"}, []string{"япони", "токио", "осака"}},
	{"KR", []string{"korea", "south korea", "seoul"}, []string{"коре", "сеул"}},
	{"KZ", []string{"kazakhstan", "almaty", "astana"}, []string{"казахстан", "алмат", "астан"}},
	{"LT", []string{"lithuania", "vilnius"}, []string{"литв", "вильнюс"}},
	{"LU", []string{"luxembourg"}, []string{"люксембург"}},
	{"LV", []string{"latvia", "riga"}, []string{"латви", "рига", "риги"}},
	{"MD", []string{"moldova", "chisinau"}, []string{"молдав", "молдов", "кишин"}},
	{"MX", []string{"mexico"}, []string{"мексик"}},
	{"MY", []string{"malaysia", "kuala lumpur"}, []string{"малайзи"}},
	{"NL", []string{"netherlands", "holland", "amsterdam"}, []string{"нидерланд", "голланди", "амстердам"}},
	{"NO", []string{"norway", "oslo"}, []string{"норвеги", "осло"}},
	{"NZ", []string{"new zealand"}, []string{"зеланди"}},
	{"PL", []string{"poland", "warsaw"}, []string{"польш", "варшав"}},
	{"PT", []string{"portugal", "lisbon"}, []string{"португали", "лиссабон"}},
	{"RO", []string{"romania", "bucharest"}, []string{"румыни", "бухарест"}},
	{"RS", []string{"serbia", "belgrade"}, []string{"серби", "белград"}},
	{"RU", []string{"russia", "moscow"}, []string{"росси", "москв", "рф"}},
	{"SE", []string{"sweden", "stockholm"}, []string{"швеци", "стокгольм"}},
	{"SG", []string{"singapore"}, []string{"сингапур"}},
	{"SI", []string{"slovenia"}, []string{"словени"}},
	{"SK", []string{"slovakia"}, []string{"словаки"}},
	{"TH", []string{"thailand", "bangkok"}, []string{"таиланд", "тайланд", "бангкок"}},
	{"TR", []string{"turkey", "turkiye", "istanbul"}, []string{"турци", "стамбул"}},
	{"TW", []string{"taiwan"}, []string{"тайван"}},
	{"UA", []string{"ukraine", "kyiv", "kiev"}, []string{"украин", "киев"}},
	{"US", []string{"united states", "usa", "america", "new york", "los angeles", "chicago", "dallas", "miami", "seattle"}, []string{"сша", "америк", "штаты", "нью", "лос"}},
	{"UZ", []string{"uzbekistan", "tashkent"}, []string{"узбекистан", "ташкент"}},
	{"VN", []string{"vietnam"}, []string{"вьетнам"}},
	{"ZA", []string{"south africa"}, []string{"юар"}},
}

// countryCodes are the codes of countries, with the codes labels use
// instead ("UK").
var countryCodes = func() map[string]string {
	m := map[string]string{"UK": "GB"}
	for _, c := range countries {
		m[c.code] = c.code
	}
	return m
}()

// ambiguousCodes are codes that are English words too ("IN", "IT"): they
// count only as the label's first or last word.
var ambiguousCodes = map[string]bool{"AM": true, "AT": true, "BE": true, "ID": true, "IN": true, "IS": true, "IT": true, "MY": true, "NO": true}

// CountryName is the English name of a country ("Poland"), or the code
// itself for one not in the table.
func CountryName(code string) string {
	for _, c := range countries {
		if c.code == code {
			words := strings.Fields(c.english[0])
			for i, w := range words {
				if len(w) <= 3 {
					words[i] = strings.ToUpper(w) // "uae", "usa"
				} else {
					words[i] = strings.ToUpper(w[:1]) + w[1:]
				}
			}
			return strings.Join(words, " ")
		}
	}
	return code
}

// CountryOfLabel reads the country a route's label names: a flag ("🇵🇱"),
// then a code ("PL-2", "[DE]") or a name ("Poland", "Варшава 1") - the first
// one in the label. "" when it names none.
func CountryOfLabel(label string) string {
	if code := flagCountry(label); code != "" {
		return code
	}
	words := strings.FieldsFunc(label, func(r rune) bool { return !unicode.IsLetter(r) })
	lower := make([]string, len(words))
	for i, w := range words {
		lower[i] = strings.ToLower(w)
	}
	// A label in capitals ("IN THE CLOUD") says nothing by a word that is a
	// code too.
	shouting := 0
	for _, w := range words {
		if len(w) > 1 && strings.ToUpper(w) == w && strings.ToLower(w) != w {
			shouting++
		}
	}
	for i, w := range words {
		code, ok := countryCodes[w]
		if ok && ambiguousCodes[w] {
			ok = (i == 0 || i == len(words)-1) && shouting == 1
		}
		if ok {
			return code
		}
		for _, c := range countries {
			for _, name := range c.english {
				parts := strings.Split(name, " ")
				if i+len(parts) <= len(lower) && slices.Equal(lower[i:i+len(parts)], parts) {
					return c.code
				}
			}
			for _, stem := range c.russian {
				if strings.HasPrefix(lower[i], stem) {
					return c.code
				}
			}
		}
	}
	return ""
}

// flagCountry is the code of the first flag in s: a pair of regional
// indicator symbols.
func flagCountry(s string) string {
	const first, last = 0x1F1E6, 0x1F1FF
	runes := []rune(s)
	for i := 0; i+1 < len(runes); i++ {
		a, b := runes[i], runes[i+1]
		if a >= first && a <= last && b >= first && b <= last {
			code := string([]rune{'A' + a - first, 'A' + b - first})
			if code == "UK" {
				return "GB"
			}
			return code
		}
	}
	return ""
}

// RouteCountry is the country of a route: the one the user gave or the exit
// check found (RouteCountries), else the one its label names; "" when
// unknown.
func (l *LocalSettings) RouteCountry(server *ServerConfig, routeID string) string {
	if c := l.RouteCountries[routeID]; c != "" {
		return c
	}
	for _, r := range server.Routes {
		if r.ID == routeID {
			return CountryOfLabel(r.Label)
		}
	}
	for _, r := range l.ExtraRoutes {
		if r.ID == routeID {
			return CountryOfLabel(r.Label)
		}
	}
	return ""
}

// GroupByCountry makes a group of each country among the routes of the
// ladder, in the order of the ladder, and puts each route of a known
// country in it. Groups the user made stay as they are, with their routes;
// a group of a country there was already (by country or by hand) is kept
// with its id, its settings and the order of its routes, and takes the
// country's routes that were in no group. newID makes the id of a new group.
func (l *LocalSettings) GroupByCountry(server *ServerConfig, newID func() string) {
	ladder := l.orderedLadder(server)
	groups := cloneGroups(l.RouteGroups)
	byCountry := map[string]int{}
	for i, g := range groups {
		if g.Country != "" {
			if _, seen := byCountry[g.Country]; !seen {
				byCountry[g.Country] = i
			}
		}
	}
	grouped := map[string]bool{}
	for _, g := range groups {
		for _, id := range g.Routes {
			grouped[id] = true
		}
	}
	for _, id := range ladder {
		if grouped[id] {
			continue
		}
		c := l.RouteCountry(server, id)
		if c == "" {
			continue
		}
		i, ok := byCountry[c]
		if !ok {
			if len(groups) >= MaxRouteGroups {
				continue
			}
			groups = append(groups, RouteGroup{ID: newID(), Label: CountryName(c), Country: c, Auto: true})
			i = len(groups) - 1
			byCountry[c] = i
		}
		if len(groups[i].Routes) < 64 {
			groups[i].Routes = append(groups[i].Routes, id)
		}
	}
	l.RouteGroups = groups
}

// JoinAutoGroups puts routes that have just appeared (not in before) into
// the group of their country, if one takes new routes (RouteGroup.Auto). A
// route the user took out of a group is not new, and stays out.
func (l *LocalSettings) JoinAutoGroups(server *ServerConfig, before []string) {
	auto := map[string]int{}
	for i, g := range l.RouteGroups {
		if g.Auto && g.Country != "" {
			if _, seen := auto[g.Country]; !seen {
				auto[g.Country] = i
			}
		}
	}
	if len(auto) == 0 {
		return
	}
	old := map[string]bool{}
	for _, id := range before {
		old[id] = true
	}
	var groups []RouteGroup
	for _, id := range l.ladderRoutes(server) {
		if old[id] || l.GroupOf(id) != nil {
			continue
		}
		i, ok := auto[l.RouteCountry(server, id)]
		if !ok {
			continue
		}
		if groups == nil {
			groups = cloneGroups(l.RouteGroups)
		}
		if len(groups[i].Routes) < 64 {
			groups[i].Routes = append(groups[i].Routes, id)
		}
		l.RouteGroups = groups
	}
}

// cloneGroups copies groups and the route list of each, so that changing
// the copy leaves the settings it came from alone.
func cloneGroups(groups []RouteGroup) []RouteGroup {
	out := make([]RouteGroup, len(groups))
	for i, g := range groups {
		g.Routes = append([]string(nil), g.Routes...)
		out[i] = g
	}
	return out
}
