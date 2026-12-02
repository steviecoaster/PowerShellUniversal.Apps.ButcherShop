$cuts = New-UDPage -Name 'Know Your Cuts' -Url '/cuts' -Content {
    New-UDElement -Tag article -Attributes @{ className = 'grf-guide' } -Content {
        New-UDElement -Tag header -Attributes @{ className = 'grf-guide-intro' } -Content {
            New-UDElement -Tag h1 -Content { 'Know your cuts. Fill your freezer your way.' }
            New-UDElement -Tag p -Content { 'A practical guide to beef, hogs, and a cut sheet that fits the way your family actually eats. The best cut is the one you will enjoy cooking, not necessarily the thickest steak or the fanciest name.' }
            New-UDElement -Tag nav -Attributes @{ className = 'grf-guide-links' } -Content {
                New-UDElement -Tag a -Attributes @{ href = '#beef' } -Content { 'Beef cuts' }
                New-UDElement -Tag a -Attributes @{ href = '#hog' } -Content { 'Hog cuts' }
                New-UDElement -Tag a -Attributes @{ href = '#thickness' } -Content { 'Steak thickness' }
                New-UDElement -Tag a -Attributes @{ href = '#menu' } -Content { 'Menu claims' }
                New-UDElement -Tag a -Attributes @{ href = '#checklist' } -Content { 'Cut-sheet checklist' }
            }
        }
        New-UDElement -Tag aside -Attributes @{ className = 'grf-guide-note' } -Content {
            New-UDElement -Tag strong -Content { 'One animal, not an unlimited meat counter.' }
            New-UDElement -Tag p -Content { 'Some choices use the same muscle, so you cannot select every option at once. Whole and half refer to your booked share, not the weight of packaged meat. Bone, trim, moisture loss, and your cutting choices affect take-home weight. Names and options vary between shops; confirm substitutions, yields, fees, and special requests with your selected butcher.' }
        }
        foreach ($section in @(
            @{
                Id = 'beef'; Title = 'Beef: match the muscle to the meal'
                Intro = 'Tender, less-worked muscles often suit quick cooking. Harder-working muscles can deliver excellent flavor with braising or other methods that soften connective tissue. A tougher cut is not automatically lower-quality meat.'
                Cards = @(
                    @{ Title = 'Chuck and shoulder'; Text = 'Chuck, arm, and English roasts are useful pot-roast choices. Ask about bone-in versus boneless, roast size, or putting selected roasts into ground beef. Chuck steaks are not interchangeable with tender loin steaks; the exact muscle and preparation matter.' }
                    @{ Title = 'Rib'; Text = 'Ribeye steaks and rib roasts come from the same rib section. More rib roast means fewer ribeye steaks from that section. Choose bone-in or boneless if offered, and match the roast size to the number you usually feed.' }
                    @{ Title = 'Short loin and tenderloin'; Text = 'T-bones and porterhouses include strip and tenderloin separated by bone. Boneless strip steaks plus tenderloin/filet are an alternative fabrication, not extra cuts on top of all your T-bones. Ask which combinations your butcher can provide.' }
                    @{ Title = 'Sirloin and round'; Text = 'Sirloin can make practical everyday steaks. Round is typically leaner and less tender; roasts, thin-sliced steaks, cube steak, or ground beef may suit your meals better. Cube steak is mechanically tenderized, not a separate premium muscle.' }
                    @{ Title = 'Brisket, plate, flank, and shank'; Text = 'Brisket and shank commonly suit long, moist cooking or other low-and-slow methods appropriate to the cut. Short ribs, skirt, and flank have distinct textures and uses. Ask whether these cuts are offered separately or normally go into trim, and slice fibrous steaks across the grain.' }
                    @{ Title = 'Ground beef, stew meat, and extras'; Text = 'Setting aside stew meat or more whole-muscle cuts generally leaves less trim for ground beef. Ask what grind blend is feasible rather than assuming an exact fat ratio. Request soup bones, liver, heart, tongue, or other extras explicitly; availability and how a share is divided vary.' }
                )
            }
            @{
                Id = 'hog'; Title = 'Hog: fresh cuts, cured favorites, and sausage'
                Intro = 'Fresh pork, cured pork, and smoked pork are different choices. Curing or smoking may add processing time and cost. Do not assume a smoked product is fully cooked; follow the processor label.'
                Cards = @(
                    @{ Title = 'Loin: chops or roasts'; Text = 'Choose chop thickness and chops per package, or reserve part of the loin as roasts if offered. Boneless chops and bone-in chops use the same area. Keeping tenderloin separate can affect which bone-in loin chops are available.' }
                    @{ Title = 'Shoulder: Boston butt and picnic'; Text = 'Boston butt is shoulder, not the rear leg. Shoulder roasts are popular for pulled pork and braising; shoulder steaks or sausage are alternatives. Sending the whole shoulder to sausage means no shoulder roasts from that meat.' }
                    @{ Title = 'Belly: bacon or fresh side'; Text = 'Bacon is generally cured belly; fresh side is uncured belly. You can ask about splitting the section if the shop offers it. Specify sliced versus slab, slice thickness, and package size. These are choices from the same belly, not two full allocations.' }
                    @{ Title = 'Leg: ham or fresh pork'; Text = 'The rear leg can become cured ham, fresh leg roasts, ham steaks, or trim depending on the shop. Whole, half, or quartered ham describes the size of that cut, not your share of the animal. Ask about bone-in, curing, smoking, and package size.' }
                    @{ Title = 'Ribs and hocks'; Text = 'Spare ribs come from the belly/side area; baby back ribs come from the loin. Leaving ribs attached to other cuts affects what can be packaged separately. Ask whether hocks should be fresh or cured/smoked, and whether feet or other extras are available.' }
                    @{ Title = 'Sausage and saved extras'; Text = 'Specify seasoning, heat level, and format: bulk, patties, small links, or big links where offered. State package weight and how you want the available sausage divided. Minimum batches and fees may apply. Request liver, heart, tongue, fat, or bones before cutting, not after pickup.' }
                )
            }
        )) {
            New-UDElement -Tag section -Attributes @{ id = $section.Id; className = 'grf-guide-section' } -Content {
                New-UDElement -Tag h2 -Content { $section.Title }
                New-UDElement -Tag p -Content { $section.Intro }
                New-UDElement -Tag div -Attributes @{ className = 'grf-guide-grid' } -Content {
                    foreach ($card in $section.Cards) {
                        New-UDCard -Content {
                            New-UDElement -Tag h3 -Content { $card.Title }
                            New-UDElement -Tag p -Content { $card.Text }
                        }
                    }
                }
            }
        }
        New-UDElement -Tag section -Attributes @{ id = 'thickness'; className = 'grf-guide-section' } -Content {
            New-UDElement -Tag h2 -Content { 'A thicker steak is not automatically a better steak' }
            New-UDElement -Tag p -Content { 'Thickness changes cooking and portion size; it does not change the muscle, add marbling, or guarantee tenderness. A thick round steak is still round. A thinner ribeye can be a better fit for a quick weeknight meal than a very thick steak intended for sharing.' }
            New-UDElement -Tag ul -Content {
                foreach ($text in @(
                    'About 3/4 inch: smaller portions and quicker cooking, but less margin between a browned surface and an overcooked center.'
                    'About 1 inch: a practical starting point for many households, not a quality standard. Choose based on the cut, appetite, and cooking method.'
                    'About 1 1/2 to 2 inches: can suit sharing and staged cooking, but takes more planning. Browning the outside alone does not tell you whether the center has reached a safe temperature.'
                    'A fixed-length loin produces fewer steaks when cut thicker. Thickness does not create more meat, and two steaks per package can mean very different meal sizes.'
                    'Ask for thickness AND steaks per package. Pick a roast weight and ground-meat package size your household will use without unwanted leftovers.'
                )) { New-UDElement -Tag li -Content { $text } }
            }
            New-UDElement -Tag p -Content { 'Use a food thermometer rather than color or a menu doneness label to judge safety. USDA guidance for whole beef and pork steaks, chops, and roasts is 145 F followed by at least a 3-minute rest; ground beef and ground pork should reach 160 F. Mechanically tenderized products require attention to their specific label instructions.' }
        }
        New-UDElement -Tag section -Attributes @{ id = 'menu'; className = 'grf-guide-section' } -Content {
            New-UDElement -Tag h2 -Content { 'Read the menu, not just the marketing' }
            New-UDElement -Tag p -Content { 'These terms are not automatically dishonest. They describe different things, and none replaces knowing the actual cut, portion, preparation, and price.' }
            New-UDElement -Tag dl -Content {
                foreach ($claim in @(
                    @{ Term = '"Prime rib" versus "USDA Prime"'; Meaning = 'Prime rib is a rib-roast dish or cut name; it does not by itself establish USDA Prime grade. USDA Prime, Choice, and Select are quality grades, not cut names. Ask whether the menu actually specifies a USDA grade. Custom-processed meat is not automatically USDA graded.' }
                    @{ Term = '"Angus" and "Wagyu"'; Meaning = 'Breed-related wording is not itself a USDA quality grade or a promise of a particular marbling level. Branded programs may have additional specifications; broad Wagyu wording does not establish Japanese origin or Japanese A5 grading. Ask about origin, program, and grade rather than treating every use as equivalent.' }
                    @{ Term = '"Tomahawk," "cowboy," and giant ounce counts'; Meaning = 'A long bone adds presentation and weight, not extra edible steak. Compare the cut, bone, trim, and intended number of diners. A menu weight may be a pre-cooking weight including bone; ask what it measures rather than comparing it directly with cooked edible meat.' }
                    @{ Term = '"Filet" or "butcher''s cut"'; Meaning = 'Filet mignon usually means beef tenderloin, prized for tenderness rather than maximum marbling. A filet-style shape or a house nickname alone is not enough to identify a muscle. Ask which cut you are buying and how it is prepared.' }
                    @{ Term = '"Dry-aged," "grass-fed," "natural," or "local"'; Meaning = 'These describe different production, handling, or sourcing attributes, not interchangeable tenderness guarantees. Aging can change flavor and cost; feeding can influence flavor and fat. Natural does not itself mean organic, grass-fed, or raised without antibiotics. Ask for the specific claim and supporting details; preferences vary.' }
                )) {
                    New-UDElement -Tag dt -Content { $claim.Term }
                    New-UDElement -Tag dd -Content { $claim.Meaning }
                }
            }
        }
        New-UDElement -Tag section -Attributes @{ id = 'checklist'; className = 'grf-guide-section' } -Content {
            New-UDElement -Tag h2 -Content { 'Before you submit your cut sheet' }
            New-UDElement -Tag ol -Content {
                foreach ($text in @(
                    'Start with your booked species, shop, and whole or half share. Your private email link opens your own sheet; this guide does not place or change an order.'
                    'Plan real meals: how many people, how often you grill, and whether you enjoy slow-cooked roasts, ribs, and sausage.'
                    'Choose steak or chop thickness, pieces per package, roast size, and ground-meat package weight. Use the units shown on your shop''s form.'
                    'Resolve either/or choices: rib roasts versus ribeyes, T-bones versus boneless strip and tenderloin options, bacon versus fresh side, ham versus fresh leg, and roasts versus sausage or grind.'
                    'Specify bones, organs, fat, curing, sausage seasoning and format, and any split requests. Confirm special requests and additional charges with the butcher; a note is a request, not a guarantee.'
                    'Check freezer space and pickup plans. Read the finished package labels and follow USDA safe handling guidance. Reopen your private cut-sheet link to review your answers while it remains valid; contact the shop promptly about changes once processing is underway.'
                )) { New-UDElement -Tag li -Content { $text } }
            }
            New-UDButton -Text 'Book a processing date' -Href '/butchershop/book' -Variant contained
        }
        New-UDElement -Tag footer -Attributes @{ className = 'grf-guide-section' } -Content {
            New-UDElement -Tag h2 -Content { 'Keep learning' }
            New-UDElement -Tag p -Content { 'General education, not a promise of a particular shop option, yield, grade, or result. Your butcher is the best source for the choices available on your order.' }
            New-UDElement -Tag div -Attributes @{ className = 'grf-guide-links' } -Content {
                New-UDElement -Tag a -Attributes @{ href = 'https://www.ams.usda.gov/grades-standards/carcass-beef-grades-and-standards' } -Content { 'USDA beef quality grades' }
                New-UDElement -Tag a -Attributes @{ href = 'https://www.fsis.usda.gov/food-safety/safe-food-handling-and-preparation/meat-catfish/meat-and-poultry-labeling-terms' } -Content { 'USDA meat labeling terms' }
                New-UDElement -Tag a -Attributes @{ href = 'https://www.foodsafety.gov/food-safety-charts/safe-minimum-internal-temperatures' } -Content { 'Safe minimum internal temperatures' }
            }
        }
    }
}
