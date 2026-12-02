(function () {

  window.initLineItemAutocomplete = function(context) {
    let scope = context || document;

    $(scope).find(".line-item-description").each(function() {
      if ($(this).data("autocomplete-initialized")) return;
      $(this).data("autocomplete-initialized", true);

      let ac = $(this).autocomplete({
        appendTo: "body",
        minLength: 2,
        // Kept on screen: on a phone a wide list of suggestions widened the page, which could leave the page
        // stuck scrolled to the side
        classes: { "ui-autocomplete": "line-item-suggestions" },
        position: { my: "left top", at: "left bottom", collision: "flipfit" },

        // Other plugins can point a description field at their own search with data-autocomplete-url. It answers
        // with the same fields as redmine_qbo's item search, plus optional ones: value (the text put in the field,
        // when it isn't the description) and note (a line shown under the suggestion). Every field is also passed
        // on with the lineitem:select event.
        source: function(request, response) {
          let url = $(this.element).data("autocomplete-url") || "/items/autocomplete";
          $.getJSON(url, { q: request.term })
            .done(function(data) {

              response(data.map(function(item) {
                return $.extend({}, item, {
                  label: item.value || item.description,
                  value: item.value || item.description,
                  price: item.price || 0
                });
              }));

            })
            .fail(function(err){
              console.error("Autocomplete error:", err);
              response([]);
            });
        },

        select: function(event, ui) {
          let $input = $(this);
          let row = $input.closest(".line-item");

          // set description into input
          $input.val(ui.item.value);

          row.find(".item-id-field").val(ui.item.id || "");

          if (ui.item.price !== undefined && row.find(".price-field").length) {
            row.find(".price-field").val(ui.item.price);
          }

          updateLineItemTotals();

          // Lets other plugins' forms fill in their own fields from the suggestion
          $input.trigger("lineitem:select", [ui.item]);

          return false;
        },

        change: function(event, ui) {
          if (!ui.item) {
            let row = $(this).closest(".line-item");
            row.find(".item-id-field").val("");
          }
        }

      });

      // Custom rendering of autocomplete suggestions. Values are set with .text() so item names,
      // SKUs and descriptions from QuickBooks can never be interpreted as HTML.
      ac.autocomplete("instance")._renderItem = function(ul, item) {
        let $box = $("<div>").addClass("autocomplete-item");
        $("<div>").addClass("item-name").text(item.name || "").appendTo($box);
        if (item.sku) {
          $("<div>").addClass("item-sku").text(item.sku).appendTo($box);
        }
        if (item.description) {
          $("<div>").addClass("item-description").text(item.description).appendTo($box);
        }
        if (item.note) {
          $("<div>").addClass("item-note").text(item.note).appendTo($box);
        }

        return $("<li>").append($box).appendTo(ul);
      };

    });
  };

  // Clear item_id when user types manually
  $(document).on("input", ".line-item-description", function(){
    let row = $(this).closest(".line-item");
    row.find(".item-id-field").val("");
  });

  function initializeAutocomplete() {
    window.initLineItemAutocomplete(document);
  }

  $(document).ready(initializeAutocomplete);
  document.addEventListener("turbo:load", initializeAutocomplete);

})();