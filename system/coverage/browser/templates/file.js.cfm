<script>
(function () {
	var box = document.getElementById( "cv-code" )
	var hits = {}
	CV.hits.forEach( function ( p ) { hits[ p[ 0 ] ] = p[ 1 ] } )
	var branches = {}
	CV.branches.forEach( function ( b ) { branches[ b[ 0 ] ] = b } )
	// A decision with many arms (a big switch) shows a few chips and a "+N more" that opens the full list
	var MAX_MISSING = 3, MAX_ALL = 6
	var grammar = Prism.languages[ CV.lang ] || Prism.languages.clike
	var esc = Prism.util.encode

	// Highlight the whole file once so strings and block comments keep their color across
	// lines, then cut the token stream into one html string per line.
	var lines = [ "" ]
	function emit( text, classes ) {
		text.split( "\n" ).forEach( function ( part, i ) {
			if ( i > 0 ) lines.push( "" )
			if ( !part.length ) return
			var html = esc( part ).replace( /\t/g, "    " )
			lines[ lines.length - 1 ] += classes ? '<span class="token ' + classes + '">' + html + "</span>" : html
		} )
	}
	function walk( tokens, inherited ) {
		tokens.forEach( function ( t ) {
			if ( typeof t === "string" ) return emit( t, inherited )
			var cls = ( inherited ? inherited + " " : "" ) + t.type + ( t.alias ? " " + [].concat( t.alias ).join( " " ) : "" )
			if ( Array.isArray( t.content ) ) walk( t.content, cls )
			else if ( typeof t.content === "string" ) emit( t.content, cls )
			else walk( [ t.content ], cls )
		} )
	}
	walk( Prism.tokenize( CV.source.join( "\n" ), grammar ), "" )

	var allBranches = false
	// A chip per arm. Beside a "not taken:" lead the label alone says it, otherwise the hit count does.
	function chip( a, withKind, plain ) {
		var text = ( withKind ? a[ 0 ] + " " : "" ) + a[ 1 ] + ( plain ? "" : " " + a[ 2 ] + "x" )
		return '<span class="arm ' + ( a[ 2 ] ? "ok" : "no" ) + '">' + esc( text ) + "</span>"
	}

	var misses = []
	var at = -1
	function render() {
	var out = ""
	CV.source.forEach( function ( _, i ) {
		var n = i + 1
		var h = hits[ n ]
		var state = h === undefined ? "n" : ( h > 0 ? "hit" : "miss" )
		var b = branches[ n ]
		var badge = "<s></s>"
		var tail = "", panel = ""
		if ( b ) {
			var full = b[ 1 ] === b[ 2 ]
			var arms = b[ 3 ]
			badge = '<s class="cv-br ' + ( full ? "cv-br--full" : "cv-br--part" ) + '" data-arms="' + n + '" title="Show the branches of this decision">' + b[ 1 ] + "/" + b[ 2 ] + "</s>"
			if ( !full ) state += " partial"
			// Default view: the smaller side. Few arms missed: list what never ran. Few arms taken: list what ran.
			var missed = arms.filter( function ( a ) { return !a[ 2 ] } )
			var taken = arms.filter( function ( a ) { return a[ 2 ] } )
			var onlyTaken = !allBranches && taken.length && taken.length < missed.length
			var shown = allBranches ? arms : ( onlyTaken ? taken : missed )
			var limit = allBranches ? MAX_ALL : MAX_MISSING
			var lead = allBranches || !shown.length ? "" : ( onlyTaken ? "only ran:" : "not taken:" )
			tail = ( lead ? '<span class="arm lead">' + lead + "</span>" : "" ) + shown.slice( 0, limit ).map( function ( a ) { return chip( a, false, !allBranches && !onlyTaken ) } ).join( "" )
			if ( shown.length > limit ) tail += '<button type="button" class="arm more" data-arms="' + n + '">+' + ( shown.length - limit ) + " more</button>"
			panel = '<div class="cv-arms" id="A' + n + '" hidden>' + arms.slice().sort( function ( x, y ) { return ( x[ 2 ] > 0 ) - ( y[ 2 ] > 0 ) } ).map( function ( a ) { return chip( a, true ) } ).join( "" ) + "</div>"
		}
		out += '<div class="cv-l ' + state + '" id="L' + n + '"><i>' + n + "</i><u>" + ( h === undefined ? "" : h + "x" ) + "</u>" + badge + "<code>" + ( lines[ i ] || " " ) + tail + "</code></div>" + panel
	} )
	box.innerHTML = out
	misses = [].slice.call( document.querySelectorAll( ".cv-l.miss" ) )
	at = -1
	}
	render()

	// Click the n/m badge or a "+N more" chip to list every arm of the decision under its line
	box.addEventListener( "click", function ( e ) {
		var t = e.target.closest( "[data-arms]" )
		if ( !t ) return
		var panel = document.getElementById( "A" + t.getAttribute( "data-arms" ) )
		if ( panel ) panel.hidden = !panel.hidden
	} )
	// Switch between "only what never ran" and "every arm" at the end of the decision lines
	var toggle = document.getElementById( "cv-branches" )
	if ( toggle ) toggle.addEventListener( "click", function () {
		allBranches = !allBranches
		toggle.classList.toggle( "active", allBranches )
		toggle.setAttribute( "aria-pressed", allBranches )
		render()
	} )

	// Jump between the lines that never ran: button or the N key, shift+N goes back
	var next = document.getElementById( "cv-next" )
	function jump( step ) {
		if ( !misses.length ) return
		misses.forEach( function ( m ) { m.classList.remove( "focus" ) } )
		at = ( at + step + misses.length ) % misses.length
		misses[ at ].classList.add( "focus" )
		misses[ at ].scrollIntoView( { block: "center", behavior: "smooth" } )
		history.replaceState( null, "", "#" + misses[ at ].id )
	}
	if ( next ) next.addEventListener( "click", function () { jump( 1 ) } )
	document.addEventListener( "keydown", function ( e ) {
		if ( e.metaKey || e.ctrlKey || e.altKey ) return
		if ( e.key === "n" ) jump( 1 )
		if ( e.key === "N" ) jump( -1 )
	} )
	// A link to #L42 lands on that line
	var m = /^#L(\d+)$/.exec( location.hash )
	if ( m ) {
		var el = document.getElementById( "L" + m[ 1 ] )
		if ( el ) { el.classList.add( "focus" ); el.scrollIntoView( { block: "center" } ) }
	}
})()
</script>
