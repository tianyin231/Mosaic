const QUOTES = [
  ["知之为知之，不知为不知，是知也。", "《论语》"],
  ["千里之行，始于足下。", "《老子》"],
  ["Stay hungry, stay foolish.", "Whole Earth Catalog"],
  ["Simplicity is the ultimate sophistication.", "Leonardo da Vinci"],
  ["不积跬步，无以至千里。", "《荀子》"],
];

let last = -1;
function another() {
  let i;
  do { i = Math.floor(Math.random() * QUOTES.length); } while (i === last && QUOTES.length > 1);
  last = i;
  mosaic.setState({ text: QUOTES[i][0], from: "—— " + QUOTES[i][1] });
  return QUOTES[i];
}

mosaic.on("another", another);
mosaic.onCommand("another", () => {
  const q = another();
  mosaic.toast(q[0]);
});

another();
