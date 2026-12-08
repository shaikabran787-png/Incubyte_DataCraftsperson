# Incubyte_DataCraftsperson

**Expectations**
This exercise is intentionally designed to assess how you think, design, and build software in an AI‑driven 
environment.

You are required to use AI tools to accelerate your work. We care about how you use them, the clarity of your 
thinking, and the quality of your engineering decisions.

**We expect you to:**
• Demonstrate clarity in thought and structured problem solving
• Show strong engineering fundamentals & product thinking
• Make thoughtful architectural and design decisions
• Write production‑quality code and tests
• Use AI intentionally while maintaining correctness and quality

Please make incremental commits so we can understand how your solution evolved.

**Problem Statement:**
I run a global airline loyalty program called SkyPoints, with lounges and partner airlines across the world. Every 
member enrolled in the program is issued a Membership Card that lets them access any partner lounge 
worldwide, redeem miles, and track their tier status.

**Current Status:**
We maintain all members in one database. There are millions of members enrolled in the program. So, I decided 
to split up the members based on the country and load them into corresponding country tables.
To pull the members as per Country, my developers should know what are all the places the Member Data is 
available. So, the data extraction will be done by our Source System. It will pull all the relevant member data 
and give us two feeds every day: a flat file of member profile data, and a semi-structured JSON feed of mileage 
