<cfscript>
	a = 3;
	b = a > 2 ? "big" : "small"; // a ternary with a comment after it
	c = ( a > 5 && a < 10 ) || b == "big";
	d = url.missing ?: "default";
</cfscript>
