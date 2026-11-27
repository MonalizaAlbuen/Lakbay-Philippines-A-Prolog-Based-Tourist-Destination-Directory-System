:- module(tourism_facts, [tourism_fact/7, default_tourism_info/3]).

% tourism_fact(Name, Province, Address, Directions, Hours, Fees, Contact).
% Sources checked 2026-11-26. Empty text means no confirmed information.
% Broad destinations have multiple independently operated attractions.
% Regional DOT contacts below are visitor-information contacts, not operators:
% https://www.tourism.gov.ph/dot/directory/local-regional-offices/

% https://www.tourismphilippines.com.au/where/boracay
% https://aklan.gov.ph/lezzgo-boracay/
tourism_fact('Boracay White Beach', 'Aklan',
    'White Beach, Boracay Island, Malay, Aklan',
    'From Caticlan Airport, transfer to Caticlan Jetty Port and take a boat to Boracay. Arrange local transport to your White Beach accommodation.',
    'Beach activities and transport have separate schedules.',
    'Island arrival involves terminal, environmental and boat charges. See the Aklan provincial entry guide for applicable rates.',
    'Official island entry information: https://aklan.gov.ph/lezzgo-boracay/').

% https://tourism.bohol.gov.ph/visitbohol-carmen/
% https://tourism.bohol.gov.ph/countryside-tour/
tourism_fact('Chocolate Hills', 'Bohol',
    'Chocolate Hills viewpoint, Carmen, Bohol',
    'Join a Bohol countryside tour to Carmen. The main viewing deck is reached by stairs.',
    '', '',
    'Carmen Tourism: 09518713581; lgucarmenbohol6319@gmail.com').

% https://intramuros.gov.ph/hours/
% https://intramuros.gov.ph/office/
tourism_fact('Intramuros', 'Manila',
    'Intramuros walled district, Manila',
    'Choose a starting landmark within the walled district, such as Fort Santiago, then explore the nearby streets and heritage sites on foot.',
    'Schedules differ by site. Fort Santiago: Monday-Friday 8 AM-10 PM (last regular entry 8 PM); Saturday-Sunday 6 AM-10 PM (last regular entry 8:30 PM).',
    'Site-specific admission. Fort Santiago: PHP 75 regular; PHP 50 for students, senior citizens and PWDs. These are not district-wide entrance fees.',
    'Intramuros Administration: https://intramuros.gov.ph/office/').

% https://galatayo.app/places/baguio/burnham-park-baguio
% https://www.tourism.gov.ph/dot/directory/local-regional-offices/
tourism_fact('Burnham Park', 'Baguio',
    'Jose Abad Santos Drive, Baguio City',
    'From central Baguio or the Harrison Road area, walk to the park. It is also accessible by local taxi.',
    'Public park; individual activities and rental services have their own schedules.',
    'Free park entry; boat rides, bicycle rentals and other activities are charged separately.',
    'DOT Cordillera visitor information: (074) 442 7014').

% https://tourismphilippines.com.au/where/palawan
% https://philippines.travel/destinations/palawan-el-nido/index
tourism_fact('El Nido', 'Palawan',
    'El Nido municipality, northern Palawan',
    'Travel to El Nido by air, or continue overland from Puerto Princesa. Arrange onward transport and island tours with a local operator.',
    'Tour departure times and access depend on the chosen attraction and sea conditions.',
    '',
    'Municipal government and tourism information: https://elnido.gov.ph/').

% https://philippines.travel/spots/batad-terraces/index
tourism_fact('Banaue Rice Terraces', 'Ifugao',
    'Banaue, Ifugao; select a specific viewpoint or terrace village when planning your visit',
    'Take a bus to Banaue and arrange local transport to your chosen viewpoint. Batad requires onward transport to the trail access point followed by walking.',
    'Outdoor viewpoints and village visits have different access arrangements; plan walking activities during daylight.',
    '',
    'DOT Cordillera visitor information: (074) 442 7014').

% https://www.tourismphilippines.com.au/where/siargao
tourism_fact('Siargao', 'Surigao del Norte',
    'Siargao Island, Surigao del Norte; General Luna is a common visitor base',
    'Fly to Sayak Airport in Del Carmen, then arrange a land transfer to your accommodation or chosen destination.',
    'Individual beaches, surf facilities and tours have separate schedules.',
    '',
    'DOT Caraga visitor information: (085) 817-2085').

% https://albay.gov.ph/wp-content/uploads/2021/05/ABR-Tourism-Link.pdf
tourism_fact('Mayon Viewpoints', 'Albay',
    'Albay province; choose a designated viewpoint such as Cagsawa Ruins in Daraga',
    'Arrange local transport to a designated public viewpoint. Follow local access restrictions around Mayon.',
    'Opening hours depend on the selected viewpoint and local access restrictions.',
    '',
    'DOT Bicol visitor information: (052) 742-5004').

% https://southernleyte.gov.ph/saint-bernard/saint-bernard-tourism/hindag-an-falls-2/
tourism_fact('hindag-an falls and forest park', 'southern leyte',
    'Barangay Hindag-an, Saint Bernard, Southern Leyte',
    'The falls resort is about 500 metres from the national road in Barangay Hindag-an.',
    'Open daily until 5 PM, according to the provincial tourism listing; opening time is not specified.',
    '',
    'DOT Eastern Visayas visitor information: (053) 830-3700; provincial tourism: https://southernleyte.gov.ph/tourism/').

% User confirmed San Juan, Southern Leyte, rather than Lake Danao in Ormoc.
% https://southernleyte.gov.ph/san-juan/san-juan-tourism-site/lake-danao-2/
tourism_fact('Danao Lake', 'Southern Leyte',
    'Lake Danao, Mount Cabalian, San Juan, Southern Leyte',
    'The provincial listing describes an approximately 8 km route from the town proper: about 7 km of road ascending from Barangay Dayanog, then about 1 km on foot. Arrange local guidance for the trek.',
    '', '',
    'DOT Eastern Visayas visitor information: (053) 830-3700; provincial tourism: https://southernleyte.gov.ph/tourism/').

default_tourism_info(Name,Province,Info) :-
    normalize_space(atom(N),Name), normalize_space(atom(P),Province),
    downcase_atom(N,LowerName), downcase_atom(P,LowerProvince),
    tourism_fact(FactName,FactProvince,A,D,H,F,C),
    downcase_atom(FactName,LowerName), downcase_atom(FactProvince,LowerProvince), !,
    Info=_{address:A,directions:D,opening_hours:H,entrance_fee:F,contact_details:C}.
default_tourism_info(_,_,_{}).
